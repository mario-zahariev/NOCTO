import ActivityKit
import Foundation

/// A bundled catalogue cannot measure city activity. Clean up after upgrades,
/// including launches where the catalogue is unavailable.
@MainActor
final class NoctoLiveActivityHandler {
    static let shared = NoctoLiveActivityHandler()
    private var isEnding = false

    private init() {}

    func endLegacyActivities() async {
        guard !isEnding else { return }
        isEnding = true
        defer { isEnding = false }
        for activity in Activity<NoctoAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
