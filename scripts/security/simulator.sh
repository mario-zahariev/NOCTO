#!/usr/bin/env bash
set -euo pipefail

device=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = [d for rt, group in json.load(sys.stdin)["devices"].items() if rt.endswith(".iOS-26-5") for d in group if d["name"] == "iPhone 17"]
print(devices[0]["udid"])
')
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b
build=(xcodebuild -project NOCTO.xcodeproj -destination "id=$device" -disableAutomaticPackageResolution -parallel-testing-enabled NO)
derived="$RUNNER_TEMP/security-derived"
"${build[@]}" -scheme NOCTOSecurityUI -configuration Release -derivedDataPath "$derived" build-for-testing
xcrun simctl install "$device" "$derived/Build/Products/Release-iphonesimulator/NOCTO.app"
xcrun simctl location "$device" set 42.6977,23.3219
xcrun simctl privacy "$device" grant location com.mario.NOCTO
"${build[@]}" -scheme NOCTOSecurityUI -configuration Release -derivedDataPath "$derived" \
  -only-testing:NOCTOSecurityUI/SecurityFlowTests/testFavoritesAndForeground test-without-building
for state in grant revoke grant; do
    xcrun simctl privacy "$device" "$state" location com.mario.NOCTO
    if [[ "$state" == revoke ]]; then
        export TEST_RUNNER_NOCTO_EXPECTED_FIRST_ID
        TEST_RUNNER_NOCTO_EXPECTED_FIRST_ID=$(python3 -c 'import json; print(json.load(open("venues.json"))[0]["id"].upper())')
    else
        unset TEST_RUNNER_NOCTO_EXPECTED_FIRST_ID
    fi
    "${build[@]}" -scheme NOCTOSecurityUI -configuration Release -derivedDataPath "$derived" \
      -only-testing:NOCTOSecurityUI/SecurityFlowTests/testDiscoveryAndMapWithConfiguredPermission test-without-building
done
"${build[@]}" -scheme NOCTO -configuration Debug -derivedDataPath "$RUNNER_TEMP/hosted-tests" test
