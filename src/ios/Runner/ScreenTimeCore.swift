import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

/// Shared by the app and the FocusMonitor extension (both targets compile this
/// file). State lives in the App Group so the extension can apply shields while
/// the app is closed.
///
/// iOS can shield whole apps / categories / web domains only; it cannot see
/// inside other apps, so there is no Reels/Shorts/DM blocking here.
enum FGCore {
    static let appGroup = "group.com.focusguard.focusguard"
    static let selectionPkg = "ios.selection"
    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }
    static let store = ManagedSettingsStore()

    struct Block: Codable, Equatable {
        var id: String
        var pkg: String
        var feature: String
        var label: String
        var enabled: Bool
        var mode: String // always | schedule | focus
        var days: [Int] // Dart: Monday = 1 ... Sunday = 7
        var startMin: Int
        var endMin: Int
    }

    // MARK: stored state

    static var blocksJSON: String {
        get { defaults.string(forKey: "blocks") ?? "[]" }
        set { defaults.set(newValue, forKey: "blocks") }
    }

    static func blocks() -> [Block] {
        (try? JSONDecoder().decode([Block].self, from: Data(blocksJSON.utf8))) ?? []
    }

    static var focusUntil: Date? {
        get { defaults.object(forKey: "focusUntil") as? Date }
        set { defaults.set(newValue, forKey: "focusUntil") }
    }

    static var lockUntil: Date? {
        get { defaults.object(forKey: "lockUntil") as? Date }
        set { defaults.set(newValue, forKey: "lockUntil") }
    }

    static var selection: FamilyActivitySelection {
        get {
            guard let d = defaults.data(forKey: "selection"),
                  let s = try? JSONDecoder().decode(FamilyActivitySelection.self, from: d) else {
                return FamilyActivitySelection()
            }
            return s
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "selection") }
    }

    static func isLocked(_ now: Date = Date()) -> Bool { (lockUntil ?? .distantPast) > now }
    static func isFocusing(_ now: Date = Date()) -> Bool { (focusUntil ?? .distantPast) > now }

    /// While locked, every enabled block must survive unchanged.
    static func isStricterOrEqual(_ newJSON: String) -> Bool {
        guard let next = try? JSONDecoder().decode([Block].self, from: Data(newJSON.utf8)) else { return false }
        let byId = Dictionary(next.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return blocks().filter(\.enabled).allSatisfy { byId[$0.id] == $0 }
    }

    // MARK: evaluation

    static func isActive(_ b: Block, now: Date) -> Bool {
        guard b.enabled else { return false }
        switch b.mode {
        case "always": return true
        case "focus": return isFocusing(now)
        case "schedule":
            let cal = Calendar.current
            let today = (cal.component(.weekday, from: now) + 5) % 7 + 1
            let yesterday = today == 1 ? 7 : today - 1
            let m = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
            if b.startMin < b.endMin { return b.days.contains(today) && m >= b.startMin && m < b.endMin }
            if b.startMin > b.endMin {
                return (b.days.contains(today) && m >= b.startMin) || (b.days.contains(yesterday) && m < b.endMin)
            }
            return b.days.contains(today)
        default: return false
        }
    }

    /// Put the shields and the lock's app-removal protection in the right state.
    static func apply(now: Date = Date()) {
        let shield = blocks().contains { $0.pkg == selectionPkg && isActive($0, now: now) }
        let sel = selection
        if shield {
            store.shield.applications = sel.applicationTokens.isEmpty ? nil : sel.applicationTokens
            store.shield.applicationCategories = sel.categoryTokens.isEmpty ? nil : .specific(sel.categoryTokens)
            store.shield.webDomains = sel.webDomainTokens.isEmpty ? nil : sel.webDomainTokens
        } else {
            store.shield.applications = nil
            store.shield.applicationCategories = nil
            store.shield.webDomains = nil
        }
        // While locked, apps (FocusGuard included) can't be deleted.
        store.application.denyAppRemoval = isLocked(now) ? true : nil
    }

    /// Ask iOS to wake the FocusMonitor extension when a session, lock or
    /// schedule window starts or ends, so shields change while the app is closed.
    static func reschedule(now: Date = Date()) {
        let center = DeviceActivityCenter()
        center.stopMonitoring()
        let cal = Calendar.current
        func oneOff(_ name: String, until end: Date) {
            // iOS needs intervals of at least 15 minutes; pad short ones (the
            // shield is still removed by apply() when the app is opened).
            let realEnd = max(end, now.addingTimeInterval(15 * 60 + 5))
            let comps: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
            let schedule = DeviceActivitySchedule(
                intervalStart: cal.dateComponents(comps, from: now),
                intervalEnd: cal.dateComponents(comps, from: realEnd),
                repeats: false)
            try? center.startMonitoring(DeviceActivityName(name), during: schedule)
        }
        if let f = focusUntil, f > now { oneOff("focus", until: f) }
        if let l = lockUntil, l > now { oneOff("lock", until: l) }
        for b in blocks() where b.enabled && b.mode == "schedule" && b.pkg == selectionPkg {
            let schedule = DeviceActivitySchedule(
                intervalStart: DateComponents(hour: b.startMin / 60, minute: b.startMin % 60),
                intervalEnd: DateComponents(hour: b.endMin / 60, minute: b.endMin % 60),
                repeats: true)
            try? center.startMonitoring(DeviceActivityName("sched_\(b.id)"), during: schedule)
        }
    }
}
