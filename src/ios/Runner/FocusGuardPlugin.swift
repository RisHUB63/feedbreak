import FamilyControls
import Flutter
import SwiftUI
import UIKit

/// Implements the same "focusguard/native" channel as Android's MainActivity.
final class FocusGuardPlugin: NSObject, FlutterPlugin {
    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "focusguard/native", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(FocusGuardPlugin(), channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let now = Date()
        switch call.method {
        case "getState":
            result(state(now))
        case "saveBlocks":
            guard let json = call.arguments as? String else { return result(nil) }
            if FGCore.isLocked(now) && !FGCore.isStricterOrEqual(json) {
                return result(FlutterError(code: "LOCKED", message: "Locked: you can add blocks, but not remove or weaken them.", details: nil))
            }
            FGCore.blocksJSON = json
            refresh()
            result(nil)
        case "startFocus":
            let end = now.addingTimeInterval(ms(call.arguments))
            if end > (FGCore.focusUntil ?? .distantPast) { FGCore.focusUntil = end }
            refresh()
            result(nil)
        case "endFocus":
            if FGCore.isLocked(now) {
                return result(FlutterError(code: "LOCKED", message: "Locked: the focus session can't be ended early.", details: nil))
            }
            FGCore.focusUntil = nil
            refresh()
            result(nil)
        case "startLock":
            let end = now.addingTimeInterval(ms(call.arguments))
            if end > (FGCore.lockUntil ?? .distantPast) { FGCore.lockUntil = end }
            refresh()
            result(nil)
        case "setOnboarded":
            FGCore.defaults.set(true, forKey: "onboarded")
            result(nil)
        case "requestAuthorization":
            Task {
                do {
                    try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                    result(true)
                } catch {
                    result(false)
                }
            }
        case "pickApps":
            if FGCore.isLocked(now) {
                return result(FlutterError(code: "LOCKED", message: "Locked: the app list can't be changed.", details: nil))
            }
            presentPicker(result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func ms(_ arg: Any?) -> TimeInterval { ((arg as? NSNumber)?.doubleValue ?? 0) / 1000 }

    private func refresh() {
        FGCore.apply()
        FGCore.reschedule()
    }

    private func state(_ now: Date) -> String {
        let blocks = (try? JSONSerialization.jsonObject(with: Data(FGCore.blocksJSON.utf8))) ?? []
        let focusMs = max(0, ((FGCore.focusUntil ?? now).timeIntervalSince(now)) * 1000)
        let lockMs = max(0, ((FGCore.lockUntil ?? now).timeIntervalSince(now)) * 1000)
        // Re-apply on every read so expired sessions are cleaned up when the app opens.
        FGCore.apply(now: now)
        let obj: [String: Any] = [
            "platform": "ios",
            "serviceOn": AuthorizationCenter.shared.authorizationStatus == .approved,
            "onboarded": FGCore.defaults.bool(forKey: "onboarded"),
            "blocks": blocks,
            "focusMs": Int(focusMs),
            "lockMs": Int(lockMs),
            "stats": [String: Int](),
            "installed": [String: Bool](),
        ]
        let data = (try? JSONSerialization.data(withJSONObject: obj)) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }

    private func presentPicker(_ result: @escaping FlutterResult) {
        guard let root = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController }).first else {
            return result(0)
        }
        var host: UIViewController?
        let view = AppPickerView(initial: FGCore.selection) { picked in
            if let picked {
                FGCore.selection = picked
                self.refresh()
            }
            host?.dismiss(animated: true)
            let s = FGCore.selection
            result(s.applicationTokens.count + s.categoryTokens.count + s.webDomainTokens.count)
        }
        let vc = UIHostingController(rootView: view)
        host = vc
        root.present(vc, animated: true)
    }
}

private struct AppPickerView: View {
    @State var selection: FamilyActivitySelection
    let onDone: (FamilyActivitySelection?) -> Void

    init(initial: FamilyActivitySelection, onDone: @escaping (FamilyActivitySelection?) -> Void) {
        _selection = State(initialValue: initial)
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            FamilyActivityPicker(selection: $selection)
                .navigationTitle("Apps to block")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { onDone(nil) } }
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { onDone(selection) } }
                }
        }
    }
}
