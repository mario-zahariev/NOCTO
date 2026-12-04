"""Verify the NOCTO Release bundle and audit direct required-reason API references."""
import argparse
import json
import plistlib
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# Source review triggers for Apple's five required-reason API families. Review new
# hits in context; this lexical inventory cannot infer SDK/internal API use.
FAMILIES = {
    "UserDefaults": r"\b(UserDefaults|NSUserDefaults|CFPreferences\w*|AppStorage)\b",
    "SystemBootTime": r"\b(systemUptime|mach_absolute_time)\b",
    "FileTimestamp": r"\b(creationDate\w*|contentModificationDate\w*|fileModificationDate|fileCreationDate|fileModificationDateAttribute|stat|fstat|lstat|fstatat|getattrlist\w*|NSFileCreationDate|NSFileModificationDate)\b",
    "DiskSpace": r"\b(volumeAvailableCapacity\w*|volumeTotalCapacity\w*|systemFreeSize|systemSize|NSFileSystemFreeSize|NSFileSystemSize|statfs|statvfs|fstatfs|fstatvfs)\b",
    "ActiveKeyboards": r"\b(activeInputModes)\b",
}

def require(condition, message):
    if not condition:
        raise ValueError(message)

def read_plist(path):
    with path.open("rb") as stream:
        return plistlib.load(stream)

def check_sources():
    actual = set()
    for folder in ("NOCTO", "Sources", "NOCTOWidgetExtension"):
        for path in (ROOT / folder).rglob("*.swift"):
            source = path.read_text()
            for group, regex in FAMILIES.items():
                if re.search(regex, source):
                    actual.add((group, path.relative_to(ROOT).as_posix()))
    expected = {("UserDefaults", "NOCTO/FavoritesManager.swift")}
    require(actual == expected, f"Review required-reason API inventory: {sorted(actual)}")

def check_manifest(path):
    manifest = read_plist(path)
    require(manifest.get("NSPrivacyTracking") is False, "Review tracking declaration")
    require(manifest.get("NSPrivacyCollectedDataTypes") == [], "Review collection declaration")
    require(manifest.get("NSPrivacyTrackingDomains", []) == [], "Review tracking domains")
    require(manifest.get("NSPrivacyAccessedAPITypes") == [{
        "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults",
        "NSPrivacyAccessedAPITypeReasons": ["CA92.1"],
    }], "Review private app preferences declaration")

def check_archive(archive):
    app = archive / "Products/Applications/NOCTO.app"
    widget = app / "PlugIns/NOCTOWidgetExtension.appex"
    require(list(app.rglob("*.appex")) == [widget], "Review embedded extensions")
    require(set(app.rglob("*.xcprivacy")) == {app / "PrivacyInfo.xcprivacy"}, "Review packaged privacy manifests")
    check_manifest(app / "PrivacyInfo.xcprivacy")
    for bundle, identifier in ((app, "com.mario.NOCTO"), (widget, "com.mario.NOCTO.WidgetExtension")):
        info = read_plist(bundle / "Info.plist")
        require(info["CFBundleIdentifier"] == identifier, "Unexpected bundle identifier")
        require((bundle / info["CFBundleExecutable"]).is_file(), "Missing bundle executable")
        require(not info.get("NSAppTransportSecurity"), "Review new ATS configuration")
        require(not info.get("UIBackgroundModes"), "Review new background capability")
        usage = {k for k in info if k.endswith("UsageDescription")}
        require(usage == ({"NSLocationWhenInUseUsageDescription"} if bundle == app else set()), "Review permission changes")
        if bundle == app:
            require(info["NSLocationWhenInUseUsageDescription"].strip(), "Missing usage description")
        else:
            require(info["NSExtension"]["NSExtensionPointIdentifier"] == "com.apple.widgetkit-extension", "Unexpected extension type")
    require(not list(app.rglob("GoogleService-Info.plist")), "Review Firebase configuration")
    require(json.loads((app / "venues.json").read_bytes()) == json.loads((ROOT / "venues.json").read_bytes()), "Catalog drift")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--archive", type=Path)
    args = parser.parse_args()
    check_sources()
    check_manifest(ROOT / "NOCTO/PrivacyInfo.xcprivacy")
    if args.archive:
        check_archive(args.archive)
    print("NOCTO privacy inventory and requested bundle checks passed")
