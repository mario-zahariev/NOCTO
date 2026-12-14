<div align="center">

<img src="docs/svg/hero-nocto-dark.svg" alt="NOCTO — Know the night. Choose the vibe." />

<br><br>

[![CI](https://github.com/mario-zahariev/NOCTO/actions/workflows/ci.yml/badge.svg)](https://github.com/mario-zahariev/NOCTO/actions/workflows/ci.yml)
[![Platform](https://img.shields.io/badge/platform-iOS%2017%2B-black?logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.10-FD5B8A?logo=swift&logoColor=white)](https://www.swift.org)
[![Xcode](https://img.shields.io/badge/Xcode-26.1%2B-147EFB?logo=xcode&logoColor=white)](https://developer.apple.com/xcode/)
[![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0D96F6?logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![MapKit](https://img.shields.io/badge/maps-MapKit-1C5D99?logo=apple&logoColor=white)](#capabilities)
[![License](https://img.shields.io/github/license/mario-zahariev/NOCTO?color=FD5B8A)](LICENSE)
[![Last Commit](https://img.shields.io/github/last-commit/mario-zahariev/NOCTO?color=333)](https://github.com/mario-zahariev/NOCTO/commits/main)

</div>

---

NOCTO is a local-first nightlife guide for Sofia: editorial venue discovery, local favorites, and clear limits on what the catalogue knows.

<details>
<summary><strong>Technical depth (for contributors)</strong></summary>

Venue records flow from `venues.json` through `NOCTOCore`'s typed decode-and-validate pipeline before any view receives data. The bundled catalogue is all-or-nothing: exactly 50 valid editorial records with unique IDs. An invalid or incomplete catalogue triggers the app’s retry screen, not a partial list. Firebase is deliberately absent; it re-enters only through a defined remote adapter contract, not as passive dependency weight.

</details>

---

## What is NOCTO?

NOCTO is a local-first iOS nightlife app for Sofia. It helps users find venues and keep favorites on-device. The candidate bundles an editorial catalogue, not a live feed.

For users:
- Browse the editorial selection on Home. View map-eligible venues on Map and saved venues in Favorites. Locations and published schedules can be approximate, disputed, or unknown.
- Save personal favorites with local persistence (`UserDefaults`).
- Choose “Наблизо” for optional on-device distance ordering. See [Privacy](PRIVACY.md).

For contributors:
- `NOCTOCore` enforces typed venue decoding and validation boundaries.
- UI layers consume validated data only; failures remain explicit and typed.

---

## Data Flow

```text
ContentView
  └── VenueRepository
        └── VenueDataSource                ← protocol boundary
              └── LocalVenueDataSource
                    └── LocalVenueRepository  (NOCTOCore)
                          └── VenueRepositoryCore → [Venue]  ← release contract enforced
                                          ↑
                                    venues.json  (bundle resource)

FavoritesManager      @MainActor · @Published UUID set · UserDefaults persistence
OperationalSnapshot   local dataset and load diagnostics; not a measure of city activity
LocationManager       CLLocationManager · authorizedWhenInUse · 100m accuracy
```

The release data source rejects malformed, mixed, duplicate-ID, or incomplete catalogues. Filtering individual invalid records is legacy-only behavior when no editorial count is required.

---

## Capabilities

| Surface | Implementation |
|---|---|
| **Home** | `HomeView` — `HeroParallaxCard` + curated `VenueCard` list |
| **Map** | `AllVenuesMapView` — MapKit annotations for map-eligible venues; approximate points are labeled as references |
| **Favorites** | `FavoritesView` — filtered by `FavoritesManager.isFavorite(_:)` |
| **Night Pulse** | Legacy diagnostic UI; hidden with the editorial catalogue, which does not start the associated Live Activity |
| **Profile** | `ProfileView` — Night Pass surface; Admin behind `#if DEBUG` only |

### Legacy diagnostics (not live)

- **Pulse index** — legacy statistic computed from local catalogue and app state. It does not measure attendance, opening status, or city activity.
- **Type mix** — distribution across venue categories (`club`, `bar`, `lounge`, `event`, `other`).
- **Latency band** — duration of the local load operation; it does not measure data freshness.
- **Completeness** — share of populated display fields in the validated venue dataset; it does not measure real-world accuracy.

---

## Requirements

| | Version |
|---|---|
| iOS deployment target | 17.0 |
| macOS (test target) | 14.0 |
| Xcode | 26.1+ (Swift 5 language mode supported) |
| Swift tools | 5.10 (package tools baseline) |
| Bundle identifier | `com.mario.NOCTO` |

---

## Project Structure

```text
NOCTO/
├── NOCTOApp.swift              @main · WindowGroup entry point
├── ContentView.swift           Root composition — async venue load, owns FavoritesManager
├── HomeView.swift              HeroParallaxCard + venue list, NavigationStack
├── VenueDetailView.swift       MapKit single-venue map, address, working hours
├── AllVenuesMapView.swift      Full-map MKCoordinateRegion, map-eligible annotations
├── FavoritesView.swift         Filtered venue list, ContentUnavailableView on empty
├── NightPulseView.swift        OperationalSnapshot cards — hero, signals, type mix, quality
├── ProfileView.swift           Night Pass identity + metrics; Admin link (#if DEBUG)
├── AdminDashboardView.swift    Dev-only operational stat list — counts, health, latency
│
├── VenueCard.swift             Type label · name · address · hours · favorite toggle
├── HeroParallaxCard.swift      ParallaxCard + accent gradient overlay, 180pt height
├── ParallaxCard.swift          3D rotation via PreferenceKey scroll position tracking
├── BlurView.swift              UIVisualEffectView bridge — .systemUltraThinMaterialDark
├── MicroFeedback.swift         ViewModifier — scaleEffect(0.98), .easeOut(0.12s) on press
│
├── FavoritesManager.swift      @MainActor ObservableObject — UUID set + UserDefaults
├── LocationManager.swift       CLLocationManagerDelegate — authorizedWhenInUse
├── OperationalSnapshot.swift   Computed: trafficIndex · typeSignals · latencyBandLabel
├── VenueRepository.swift       Composes any VenueDataSource
├── VenueDataSource.swift       Protocol + LocalVenueDataSource concrete adapter
├── Venue.swift                 typealias Venue = NOCTOCore.Venue
│
├── NoctoTheme.swift            Design tokens: background #050609 · accent #FD5B8A
├── Color+Hex.swift             Color(hex:) — Scanner, sRGB, 6-digit only
└── Haptics.swift               UIImpactFeedbackGenerator(.light) · .notificationOccurred(.success)

Sources/NOCTOCore/
├── VenueCore.swift             Venue model — Codable · Identifiable · CLLocationCoordinate2D
│                               isValid: non-empty name + coordinate bounds
├── VenueRepositoryCore.swift   JSONDecoder → filter(\.isValid) — throws .invalidJSON / .noValidVenues
└── LocalVenueRepository.swift  Bundle resource lookup → Data → VenueRepositoryCore

Tests/NOCTOCoreTests/
└── VenueRepositoryCoreTests    valid payload · invalid JSON · all-invalid venue entries

scripts/
├── validate_venues_json.py     legacy and editorial inputs · UUID · catalogue/rights consistency
└── ci/check_firebase_detached.sh  Guards Firebase detachment and example plist placeholder values
```

---

## Quick Start

NOCTO is currently source-first in this repository. Public TestFlight or App Store distribution is not declared here yet.

```zsh
git clone https://github.com/mario-zahariev/NOCTO.git
cd NOCTO
open NOCTO.xcodeproj
# Select NOCTO scheme → run on iOS 17+ simulator or device
```

**Load venues from the app bundle:**

```swift
import NOCTOCore

let venues = try LocalVenueRepository(editorialCount: 50).loadVenues()
// [Venue] — complete editorial catalogue, or a typed error
```

**Decode from raw Data:**

```swift
import NOCTOCore

let venues = try VenueRepositoryCore().decode(from: data)
// throws for invalid JSON, duplicate valid IDs or a dataset with no valid records
```

---

## NOCTOCore Package

Referenced as a local Swift package via the `.` relative path in `NOCTO.xcodeproj`. Once semantic version tags are published:

```swift
.package(
    url: "https://github.com/mario-zahariev/NOCTO.git",
    from: "1.0.0"
)
```

Add `NOCTOCore` to target dependencies. Use `main` as a temporary fallback only. Do not pin to commit SHAs in shared documentation.

---

## Data Contract

Every record in `venues.json` must satisfy `scripts/validate_venues_json.py` and `VenueCore.isValid` at decode time.

```json
{
  "id":           "A8E1F9E4-3C2A-4F3E-9B7D-123456789ABC",
  "name":         "Fixture Club",
  "imageName":    "fixture",
  "type":         "club",
  "description":  "Премиум клубно преживяване с фокус върху house и melodic nights.",
  "latitude":     42.6977,
  "longitude":    23.3219,
  "address":      "Example address",
  "workingHours": "22:00-06:00"
}
```

The legacy JSON shape above is illustrative only; it is not a real venue record. The editorial catalogue adds structured schedule, provenance and coordinate precision. Published schedules do not establish current opening status. A map reference does not attest to an entrance; hidden entries do not receive a map pin. Blank legacy hours in editorial records are intentional. See [the catalogue contract](docs/catalog/README.md) for validation and photo rules.

**Venue types:** `club` · `bar` · `lounge` · `event` · `other`

---

## CI Pipeline

The following commands run core checks locally. GitHub CI also runs lint, security and simulator visual gates; applicability is defined in the workflows.

```zsh
# 1. Firebase detachment guard
bash scripts/ci/check_firebase_detached.sh

# 2. Venue schema validation
python3 scripts/validate_venues_json.py

# 3. NOCTOCore unit tests
swift test

# 4. App smoke build
xcodebuild -project NOCTO.xcodeproj \
           -scheme NOCTO \
           -sdk iphonesimulator \
           -destination 'generic/platform=iOS Simulator' \
           build
```

Dependabot keeps GitHub Actions runners and the Swift package graph current on a weekly cadence.

### Documentation and Coverage Artifacts

The `Docs and Coverage` workflow generates review artifacts when package sources,
tests, `Package.swift`, or the workflow itself change:

- Swift package coverage JSON
- `NOCTOCore` DocC archive

It can also be started manually from GitHub Actions when documentation or
coverage evidence is needed outside a pull request.

---

## Linting

SwiftLint runs against `NOCTO/` and `Sources/`. Key configuration in `.swiftlint.yml`:

- `force_cast` → **error**
- `force_try` → **error**
- `force_unwrapping` → opt-in, flagged
- Line length: warning at 140, error at 180
- `todo` disabled — tracked in roadmap instead

---

## Firebase

Fully detached at every level.

```
no FirebaseApp.configure()
no firebase-ios-sdk package reference in project.pbxproj
no FirebaseAnalytics or FirebaseFirestore target linkage
no GoogleService-Info.plist in target Build Resources
NOCTO/GoogleService-Info.plist remains ignored and local-only
NOCTO/GoogleService-Info.plist.example remains the tracked placeholder fixture
```

`scripts/ci/check_firebase_detached.sh` scans `NOCTO.xcodeproj/project.pbxproj` for Firebase linkage markers and fails the build if any are found, if `GoogleService-Info.plist` is re-added to Build Resources, if the real `NOCTO/GoogleService-Info.plist` becomes tracked by git, or if `NOCTO/GoogleService-Info.plist.example` is missing or no longer contains the expected placeholder values.

Firebase re-enters only when a remote `VenueDataSource` adapter exists — with a defined contract, security rules, health metrics, and a fallback strategy. Not before.

```zsh
# Create a local Firebase config only when intentionally testing Firebase locally
cp NOCTO/GoogleService-Info.plist.example NOCTO/GoogleService-Info.plist
```

---

## Roadmap

| Area | Status | Next |
|---|---|---|
| Local venue intelligence | ✦ Active | Preserve provenance and avoid unsupported live claims |
| Profile · Night Pass | ✦ Active | Real user state and preference persistence |
| Admin | ✦ Done (Dev-only) | Keep `#if DEBUG` gate in `ProfileView`; keep it out of consumer navigation |
| Remote backend | ◯ Planned | Define `VenueDataSource` remote adapter contract first |
| UI coverage | ◯ Planned | Maintain simulator snapshots and verify release behavior on device |

---

<div align="center">

[Contributing](CONTRIBUTING.md) &nbsp;·&nbsp; [Code of Conduct](CODE_OF_CONDUCT.md) &nbsp;·&nbsp; [Security](SECURITY.md) &nbsp;·&nbsp; [License](LICENSE) &nbsp;·&nbsp; [Architecture](docs/ARCHITECTURE.md) &nbsp;·&nbsp; [Product Bible](docs/PRODUCT_BIBLE.md)

<br>

<sub>NOCTO — signal over noise.</sub>

<br><br>

</div>

## Development quality gates

On macOS with Xcode 26.6, the iOS 26.5 simulator, SwiftLint 0.63.3,
Gitleaks 8.28.0 and Semgrep 1.167.0 installed:

```sh
make validate
```

This command stops at the first failed lint, security, Firebase, dataset, unit
or snapshot gate. `make data` runs portable dataset checks and Python regression
tests; `make coverage` enforces at least 70% production Swift line coverage.
Coverage includes `NOCTOCore` and package-tested app logic, and excludes test code.
The CI job summary shows the percentage and retains the JSON and profiling data.

`make docs` generates `.build/docc/NOCTOCore.doccarchive`, which opens in Xcode.
Hosted DocC publication still requires a configured Pages destination.

Snapshot baselines use Xcode 26.6 / iOS 26.5, English system locale, Sofia time,
large Dynamic Type, disabled animations and a fixed viewport. The manual **Record snapshot baselines
for review** workflow produces candidate PNGs from the selected branch. Review
the images and commit them through a normal PR; the workflow has no write access
and never replaces approved baselines automatically. Missing baselines fail CI.

Release Please maintains a conventional-commit release PR, `CHANGELOG.md`,
`version.txt` and version tags after the release PR is reviewed and merged.
The initial package version follows the project's 1.0 marketing version. Xcode
build numbers and signing remain separate. GitHub must permit Actions to create
PRs; PRs created with `GITHUB_TOKEN` need a human event to trigger PR workflows.

The weekly venue workflow validates the existing dataset and runs the complete
CI smoke suite. A verified upstream feed is still required for automated factual
venue updates; passing validation does not certify that opening hours are current.
