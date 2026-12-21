import DeviceActivity
import Foundation

/// Woken by iOS at the start/end of a focus session, lock or schedule window
/// (see FGCore.reschedule). Re-evaluates and updates the shields.
final class FocusMonitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        FGCore.apply(now: Date().addingTimeInterval(5))
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        FGCore.apply(now: Date().addingTimeInterval(5))
    }
}
