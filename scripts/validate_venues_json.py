#!/usr/bin/env python3

import hashlib
import json
import re
import sys
from pathlib import Path
from urllib.parse import urlsplit
from uuid import UUID


ROOT = Path(__file__).resolve().parents[1]
VENUES_PATH = ROOT / "venues.json"
EDITORIAL_PATH = ROOT / "docs/catalog/editorial-review.json"
RIGHTS_PATH = ROOT / "docs/catalog/photography-rights.json"
RESERVE_PATH = ROOT / "docs/catalog/reserve-catalogue.json"
RELEASE_CATALOGUE_COUNT = 50
MAXIMUM_CATALOGUE_BYTES = 1_048_576  # VenueRepositoryCore.maximumBytes
UUID_PATTERN = re.compile(r'[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}')

ALLOWED_TYPES = {"club", "bar", "lounge", "event", "other"}
REQUIRED_FIELDS = {
    "id": str,
    "name": str,
    "imageName": str,
    "type": str,
    "description": str,
    "latitude": (int, float),
    "longitude": (int, float),
    "address": str,
    "workingHours": str,
}


def fail(message: str) -> None:
    print(f"[venues-schema] ERROR: {message}", file=sys.stderr)
    raise SystemExit(1)


HOURS_PATTERN = re.compile(r"(?:[01]\d|2[0-3]):[0-5]\d-(?:[01]\d|2[0-3]):[0-5]\d", re.ASCII)


def validate_required_fields(entry: dict, index: int) -> None:
    missing = [key for key in REQUIRED_FIELDS if key not in entry]
    if missing:
        fail(f"entry #{index} missing fields: {', '.join(missing)}")

    for field, field_type in REQUIRED_FIELDS.items():
        value = entry[field]
        if isinstance(value, bool) or not isinstance(value, field_type):
            fail(f"entry #{index} field '{field}' has invalid type: {type(value).__name__}")

    for field in ("name", "description", "address"):
        if not entry[field].strip():
            fail(f"entry #{index} has empty '{field}'")


def validate_entry(entry: dict, index: int) -> None:
    validate_required_fields(entry, index)
    if "editorial" in entry:
        validate_editorial(entry, index)
    else:
        if not HOURS_PATTERN.fullmatch(entry["workingHours"]):
            fail(f"entry #{index} 'workingHours' must be HH:mm-HH:mm")
        if not entry["imageName"].strip():
            fail(f"entry #{index} has empty 'imageName'")

    if not UUID_PATTERN.fullmatch(entry["id"]):
        fail(f"entry #{index} 'id' must be a hyphenated UUID")

    if entry["type"] not in ALLOWED_TYPES:
        fail(f"entry #{index} has invalid 'type': {entry['type']}")

    for field, limit in (("latitude", 90), ("longitude", 180)):
        # Range-check the original number: converting very large JSON ints to
        # float can raise OverflowError before the validator can explain why.
        value = entry[field]
        if not -limit <= value <= limit:
            fail(f"entry #{index} {field} out of range")


DAYS = ("mon", "tue", "wed", "thu", "fri", "sat", "sun")
CLOCK = re.compile(r"(?:[01][0-9]|2[0-3]):[0-5][0-9]")
SAFE_ASSET_NAME = re.compile(r"[a-z0-9][a-z0-9_-]{0,80}")


def https_url(value):
    if not isinstance(value, str) or not value.startswith("https://") or any(c.isspace() for c in value):
        return False
    try:
        parts = urlsplit(value)
        return bool(parts.hostname) and parts.username is None and parts.password is None and "%" not in parts.netloc
    except ValueError:
        return False


def validate_editorial(entry, index):
    editor = entry["editorial"]
    if not isinstance(editor, dict):
        fail(f"entry #{index} invalid editorial object")
    required = {"area", "music", "schedule", "sourceURL", "pin", "photo"}
    supported = required | {"scheduleSourceURL", "entranceHint"}
    if not required <= editor.keys() <= supported:
        fail(f"entry #{index} unknown or incomplete editorial fields")
    if any(not isinstance(editor[k], str) or not editor[k].strip() for k in ("area", "music")):
        fail(f"entry #{index} missing area or music")
    if "entranceHint" in editor and (not isinstance(editor["entranceHint"], str) or not editor["entranceHint"].strip()):
        fail(f"entry #{index} invalid entrance hint")
    if editor.get("pin") not in ("venue", "area", "hidden") or not https_url(editor.get("sourceURL")):
        fail(f"entry #{index} invalid pin confidence or source")
    if not (42.54 <= entry["latitude"] <= 42.84 and 23.14 <= entry["longitude"] <= 23.57):
        fail(f"entry #{index} editorial point is outside the Sofia bounds")
    if editor["photo"] == "fallback":
        if entry["imageName"]:
            fail(f"entry #{index} fallback must not name an image asset")
    elif editor["photo"] == "licensed":
        if not SAFE_ASSET_NAME.fullmatch(entry["imageName"]):
            fail(f"entry #{index} invalid licensed image key")
    else:
        fail(f"entry #{index} invalid photo status")
    if entry["workingHours"]:
        fail(f"entry #{index} editorial records must not expose legacy hours")
    schedule = editor.get("schedule")
    if not isinstance(schedule, dict) or set(schedule) != {"status", "timeZone", "days"}:
        fail(f"entry #{index} invalid schedule object")
    state, week = schedule["status"], schedule["days"]
    if state not in ("weekly", "events", "conflicting", "unknown") or schedule["timeZone"] != "Europe/Sofia":
        fail(f"entry #{index} invalid schedule state or timezone")
    if not isinstance(week, list) or bool(week) != (state == "weekly"):
        fail(f"entry #{index} only weekly schedules may list days")
    if state == "weekly" and not https_url(editor.get("scheduleSourceURL")):
        fail(f"entry #{index} missing source for weekly hours")
    if state != "weekly" and "scheduleSourceURL" in editor:
        fail(f"entry #{index} weeks without published hours cannot claim a schedule source")
    seen = set()
    for window in week:
        if not isinstance(window, dict) or set(window) not in ({"day"}, {"day", "opens", "closes"}):
            fail(f"entry #{index} invalid weekly interval shape")
        weekday = window["day"]
        if weekday not in DAYS or weekday in seen:
            fail(f"entry #{index} duplicate or unknown weekday")
        seen.add(weekday)
        if "opens" in window:
            start, end = window["opens"], window["closes"]
            if not all(isinstance(t, str) and CLOCK.fullmatch(t) for t in (start, end)) or start == end:
                fail(f"entry #{index} invalid clock interval")


def validate_reserve_index(reserve, review_by_id):
    expected = {i: row for i, row in review_by_id.items() if row["state"] != "selected"}
    if not isinstance(reserve, list):
        fail("reserve catalogue must be an array")
    seen = set()
    for row in reserve:
        if not isinstance(row, dict) or set(row) not in ({"id", "name", "state"}, {"id", "name", "state", "reason"}):
            fail("invalid reserve catalogue row")
        identifier = row["id"]
        if not isinstance(identifier, str) or identifier in seen or identifier not in expected:
            fail("reserve catalogue has a duplicate, unknown, or selected ID")
        source = expected[identifier]
        if (row["name"], row["state"]) != (source["name"], source["state"]):
            fail(f"reserve identity or state mismatch in {identifier}")
        if "reason" in row and (not isinstance(row["reason"], str) or not row["reason"].strip()):
            fail(f"empty reserve reason in {identifier}")
        seen.add(identifier)
    if seen != expected.keys():
        fail("reserve catalogue does not cover every non-selected editorial identity")


def validate_catalogue_links(data):
    if len(data) != RELEASE_CATALOGUE_COUNT:
        fail(f"editorial release must contain exactly {RELEASE_CATALOGUE_COUNT} records, got {len(data)}")
    review = json.loads(EDITORIAL_PATH.read_text())
    rights = json.loads(RIGHTS_PATH.read_text())
    all_rows = review["records"]
    index = {x["id"].lower(): x for x in all_rows}
    if len(index) != len(all_rows) or set(rights) != set(index):
        fail("duplicate or unmatched editorial / photograph identities")
    if any(x["state"] not in {"selected", "reserve", "hold_missing_pin"} for x in all_rows):
        fail("unsupported editorial selection state")
    validate_reserve_index(json.loads(RESERVE_PATH.read_text()), index)
    bundled = {x["id"].lower(): x for x in data}
    selected = {i for i, x in index.items() if x["state"] == "selected"}
    if set(bundled) != selected:
        fail("runtime IDs do not match selected editorial identities")
    for identifier, ref in index.items():
        field_sources = {ref["editorial"]["sourceURL"]}
        if "scheduleSourceURL" in ref["editorial"]:
            field_sources.add(ref["editorial"]["scheduleSourceURL"])
        if ref["coordinateEvidence"]:
            field_sources.add(ref["coordinateEvidence"]["source"])
        field_sources.add(ref["evidence"]["originalProgram"]["url"])
        if ref["evidence"]["pastDatedProgram"]:
            field_sources.add(ref["evidence"]["pastDatedProgram"]["url"])
        if ref["evidence"]["exampleAdmission"]:
            field_sources.add(ref["evidence"]["exampleAdmission"]["source"])
        if ref["evidence"]["pricePosition"]:
            field_sources.add(ref["evidence"]["pricePosition"]["source"])
        if not field_sources <= ref["sources"].keys() or any(not https_url(x) for x in ref["sources"]):
            fail(f"missing field evidence for {identifier}")
        if re.search(r"https?://|\bwww\.|(?:instagram|facebook)\.com", ref["notes"], re.I):
            fail(f"misplaced URL fragment in editorial note {identifier}")
        if rights[identifier]["venue"] != ref["name"] or rights[identifier]["address"] != ref["address"]:
            fail(f"photo record venue mismatch {identifier}")
    approved_hashes = set()
    for identifier, venue in bundled.items():
        ref = index[identifier]
        for key in ("name", "type", "description", "address", "editorial"):
            if venue[key] != ref[key]:
                fail(f"editorial/runtime mismatch in {identifier} {key}")
        for key in ("latitude", "longitude"):
            if venue[key] != ref["coordinateEvidence"][key]:
                fail(f"geography mismatch in {identifier}")
        licence = rights[identifier]
        if licence["status"] != venue["editorial"]["photo"]:
            fail(f"photo status mismatch in {identifier}")
        if licence["status"] == "fallback":
            if licence["approvedAsset"] is not None:
                fail(f"fallback may not declare a licensed asset in {identifier}")
        else:
            validate_licensed_asset(venue["imageName"], licence, identifier)
            digest = licence["approvedAsset"]["sha256"]
            if digest in approved_hashes:
                fail("one photograph cannot identify multiple venues")
            approved_hashes.add(digest)

    old_ids = {x["id"] for x in review["previousIdentities"]}
    canonical_reuse = {i for i, x in index.items() if x["identityPolicy"] == "reuse_verified_legacy"}
    if set(bundled) & old_ids != canonical_reuse:
        fail("legacy favourites UUID mapping differs from the verified reuse list")


def validate_licensed_asset(image_key, licence, identifier):
    asset = licence.get("approvedAsset") or {}
    fields = ("assetName", "author", "permissionReference", "captureDate", "sourceURL", "attribution", "sha256", "fileName", "territory", "validity")
    if any(not isinstance(asset.get(k), str) or not asset[k].strip() for k in fields):
        fail(f"incomplete photo clearance in {identifier}")
    if asset["assetName"] != image_key or not https_url(asset["sourceURL"]):
        fail(f"wrong photo association in {identifier}")
    if not {"iOS", "App Store", "marketing"} <= set(asset.get("channels", [])):
        fail(f"photo rights do not cover the authorized distribution channels for {identifier}")
    file_name = asset["fileName"]
    if file_name != Path(file_name).name or not file_name.lower().endswith((".jpg", ".jpeg", ".png", ".heic")):
        fail(f"invalid photo file name in {identifier}")
    imageset = ROOT / "NOCTO/Assets.xcassets" / f"{image_key}.imageset"
    image = imageset / file_name
    manifest = imageset / "Contents.json"
    try:
        slots = json.loads(manifest.read_text())["images"]
    except (OSError, KeyError, ValueError):
        fail(f"photo imageset manifest is missing or invalid for {identifier}")
    slot_files = {x["filename"] for x in slots if x.get("filename")}
    if slot_files != {file_name}:
        fail(f"imageset contains another or missing photo for {identifier}")
    if not image.is_file() or hashlib.sha256(image.read_bytes()).hexdigest() != asset["sha256"]:
        fail(f"photo asset bytes do not match clearance in {identifier}")


def main() -> None:
    if not VENUES_PATH.exists():
        fail(f"file not found: {VENUES_PATH}")

    try:
        with VENUES_PATH.open("rb") as stream:
            raw = stream.read(MAXIMUM_CATALOGUE_BYTES + 1)
        if len(raw) > MAXIMUM_CATALOGUE_BYTES:
            fail(f"file exceeds the runtime limit of {MAXIMUM_CATALOGUE_BYTES} bytes")
        data = json.loads(raw.decode("utf-8"))
    except (OSError, UnicodeError, ValueError) as exc:
        fail(f"invalid JSON: {exc}")

    if not isinstance(data, list):
        fail("root JSON must be an array")
    if len(data) < 10:
        fail(f"dataset too small: expected >= 10 entries, got {len(data)}")

    seen_ids = set()
    for idx, entry in enumerate(data):
        if not isinstance(entry, dict):
            fail(f"entry #{idx} must be an object")
        validate_entry(entry, idx)
        identifier = UUID(entry["id"])
        if identifier in seen_ids:
            fail(f"entry #{idx} duplicates venue id: {identifier}")
        seen_ids.add(identifier)

    if not all("editorial" in row for row in data):
        fail("the bundled catalogue must contain only editorial records")
    validate_catalogue_links(data)
    print(f"[venues-schema] OK: validated {len(data)} entries")


if __name__ == "__main__":
    main()
