import contextlib
import copy
import importlib.util
import io
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("validator", ROOT / "scripts/validate_venues_json.py")
validator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(validator)


class VenueValidationTests(unittest.TestCase):
    def setUp(self):
        self.payload = json.loads((ROOT / "venues.json").read_text())
        self.entry = dict(self.payload[0], imageName="fixture", workingHours="22:00-04:00")
        self.entry.pop("editorial", None)

    def assert_invalid(self, **changes):
        entry = copy.deepcopy(self.entry)
        entry.update(changes)
        with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            validator.validate_entry(entry, 0)

    def test_boolean_coordinates_are_not_numbers(self):
        self.assert_invalid(latitude=True)
        self.assert_invalid(longitude=False)

    def test_nonfinite_and_out_of_range_coordinates(self):
        for value in [float("nan"), float("inf"), -91, 91]:
            self.assert_invalid(latitude=value)

    def test_unrepresentably_large_integer_coordinate_fails_cleanly(self):
        for field in ("latitude", "longitude"):
            self.assert_invalid(**{field: 10**400})

    def test_id_must_use_foundation_uuid_wire_shape(self):
        raw = self.entry["id"]
        for value in (raw.replace("-", ""), "{" + raw + "}", "urn:uuid:" + raw):
            with self.subTest(value=value):
                self.assert_invalid(id=value)
        for value in (raw.lower(), raw.upper()):
            validator.validate_entry(dict(self.entry, id=value), 0)

    def test_oversized_valid_json_fails_at_runtime_byte_limit(self):
        import tempfile
        from unittest.mock import patch
        raw = (ROOT / "venues.json").read_bytes()
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "venues.json"
            with patch.object(validator, "VENUES_PATH", path), contextlib.redirect_stdout(io.StringIO()):
                path.write_bytes(raw.ljust(1_048_576, b" "))
                validator.main()
                path.write_bytes(raw.ljust(1_048_577, b" "))
                with contextlib.redirect_stderr(io.StringIO()) as errors, self.assertRaises(SystemExit):
                    validator.main()
                self.assertIn("runtime limit of 1048576 bytes", errors.getvalue())

    def test_invalid_hours(self):
        for hours in ["22:00--04:00", "24:00-04:00", "22:60-04:00", "22:00", "", "22:٠٠-04:00", "２２:００-04:00"]:
            self.assert_invalid(workingHours=hours)

    def test_empty_description_is_rejected(self):
        self.assert_invalid(description="  ")

    def test_valid_overnight_hours(self):
        self.entry["workingHours"] = "22:00-04:00"
        validator.validate_entry(self.entry, 0)

    def test_duplicate_ids_are_rejected_case_insensitively(self):
        import tempfile
        data = [dict(self.entry, id=self.entry["id"].upper()), dict(self.entry, id=self.entry["id"].lower())] * 5
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "venues.json"
            path.write_text(json.dumps(data))
            original = validator.VENUES_PATH
            try:
                validator.VENUES_PATH = path
                with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                    validator.main()
            finally:
                validator.VENUES_PATH = original

    def test_release_refuses_an_entirely_legacy_catalogue(self):
        import tempfile
        from unittest.mock import patch
        rows = [dict(row, imageName="fixture", workingHours="22:00-04:00") for row in self.payload]
        for row in rows:
            row.pop("editorial")
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "venues.json"
            path.write_text(json.dumps(rows))
            with patch.object(validator, "VENUES_PATH", path), contextlib.redirect_stderr(io.StringIO()) as errors:
                with self.assertRaises(SystemExit):
                    validator.main()
                self.assertIn("only editorial records", errors.getvalue())

    def test_selected_catalogue_matches_editorial_and_photo_registers(self):
        for index, row in enumerate(self.payload):
            validator.validate_entry(row, index)
        validator.validate_catalogue_links(self.payload)

    def test_editorial_release_requires_exactly_50_rows(self):
        for rows in (self.payload[:-1], [*self.payload, self.payload[0]]):
            with contextlib.redirect_stderr(io.StringIO()) as stderr, self.assertRaises(SystemExit):
                validator.validate_catalogue_links(rows)
            self.assertIn("must contain exactly 50 records", stderr.getvalue())

    def test_reserve_index_rejects_duplicates_omissions_and_selected_ids(self):
        review = json.loads(validator.EDITORIAL_PATH.read_text())["records"]
        index = {x["id"]: x for x in review}
        reserve = json.loads(validator.RESERVE_PATH.read_text())
        active = next(x for x in review if x["state"] == "selected")
        fake = {key: active[key] for key in ("id", "name", "state")}
        for rows in (reserve[:-1], [*reserve, reserve[0]], [*reserve, fake]):
            with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                validator.validate_reserve_index(rows, index)

    def test_editorial_rejects_reassuring_legacy_data_and_fake_photo(self):
        editorial = self.payload[0]
        for edit in (dict(workingHours="23:00-05:00"), dict(imageName="a_different_venue"),
                     dict(latitude=0), dict(longitude=True)):
            with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                validator.validate_entry(dict(editorial, **edit), 0)

    def test_weekly_source_and_after_midnight(self):
        row = copy.deepcopy(next(x for x in self.payload if x["editorial"]["schedule"]["status"] == "weekly"))
        schedule = row["editorial"]["schedule"]
        schedule["days"] = [{"day":"fri","opens":"23:00","closes":"06:00"},{"day":"sun"}]
        validator.validate_entry(row, 0)
        duplicate = dict(schedule["days"][0])
        schedule["days"].append(duplicate)
        with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            validator.validate_entry(row, 0)
        schedule["days"].pop()
        for start, end in [("24:00","06:00"),("23:00","23:00"),("23:00","06:60")]:
            schedule["days"][0].update(opens=start, closes=end)
            with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                validator.validate_entry(row, 0)

    def test_conflict_cannot_supply_weekly_times(self):
        current = copy.deepcopy(next(x for x in self.payload if x["editorial"]["schedule"]["status"] == "conflicting"))
        current["editorial"]["schedule"]["days"] = [{"day":"fri","opens":"23:00","closes":"04:00"}]
        with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            validator.validate_entry(current, 0)

    def test_published_names_cannot_steal_retired_favorites(self):
        current = {x["id"].lower(): x["name"] for x in self.payload}
        old = json.loads(validator.EDITORIAL_PATH.read_text())["previousIdentities"]
        old_ids = {x["id"].lower() for x in old}
        self.assertEqual(
            {current[i] for i in old_ids & current.keys()},
            {"Bedroom Club", "Yalta Club", "Tell Me", "Бар Петък", "Sense Rooftop Bar", "Carrusel Club"}
        )

    def test_credentials_and_fake_asset_authority_are_not_supported(self):
        current = copy.deepcopy(self.payload[0])
        for url in ("http://example.org", "https://user@example.org", "https://%61.example.org"):
            current["editorial"]["sourceURL"] = url
            with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                validator.validate_entry(current, 0)


if __name__ == "__main__":
    unittest.main()
