import importlib.util
import plistlib
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "security/check_archive.py"
spec = importlib.util.spec_from_file_location("check_archive", SCRIPT)
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


class ArchiveTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.archive = Path(tmp.name)
        self.app = self.archive / "Products/Applications/NOCTO.app"
        self.widget = self.app / "PlugIns/NOCTOWidgetExtension.appex"
        self.widget.mkdir(parents=True)
        for bundle, identifier in [(self.app, "com.mario.NOCTO"), (self.widget, "com.mario.NOCTO.WidgetExtension")]:
            info = {"CFBundleIdentifier": identifier, "CFBundleExecutable": "program"}
            if bundle == self.app:
                info["NSLocationWhenInUseUsageDescription"] = "Find places nearby"
            else:
                info["NSExtension"] = {"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"}
            (bundle / "Info.plist").write_bytes(plistlib.dumps(info))
            (bundle / "program").touch()
        self.manifest = self.app / "PrivacyInfo.xcprivacy"
        self.manifest.write_bytes((audit.ROOT / "NOCTO/PrivacyInfo.xcprivacy").read_bytes())
        (self.app / "venues.json").write_bytes((audit.ROOT / "venues.json").read_bytes())

    def test_baseline(self):
        audit.check_archive(self.archive)

    def test_missing_manifest(self):
        self.manifest.unlink()
        with self.assertRaises(ValueError):
            audit.check_archive(self.archive)

    def test_wrong_reason(self):
        manifest = audit.read_plist(self.manifest)
        manifest["NSPrivacyAccessedAPITypes"][0]["NSPrivacyAccessedAPITypeReasons"] = ["1C8F.1"]
        self.manifest.write_bytes(plistlib.dumps(manifest))
        with self.assertRaises(ValueError):
            audit.check_archive(self.archive)

    def test_widget_transport_override(self):
        info = audit.read_plist(self.widget / "Info.plist")
        info["NSAppTransportSecurity"] = {"NSAllowsArbitraryLoads": True}
        (self.widget / "Info.plist").write_bytes(plistlib.dumps(info))
        with self.assertRaises(ValueError):
            audit.check_archive(self.archive)
