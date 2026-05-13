import Foundation
import AppKit
import CoreGraphics

struct AppInfo {
    let name: String
    let bundleId: String?
    let windowTitle: String
    let pid: pid_t?
}

final class AppObserver {

    func getCurrentApp() -> AppInfo {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else {
            return AppInfo(name: "Unknown", bundleId: nil, windowTitle: "", pid: nil)
        }

        let windowTitle = getWindowTitle(for: frontApp)

        return AppInfo(
            name: frontApp.localizedName ?? "Unknown",
            bundleId: frontApp.bundleIdentifier,
            windowTitle: windowTitle,
            pid: frontApp.processIdentifier
        )
    }

    /// Returns the frontmost window title for a given PID using CGWindowList —
    /// reads from the window server cache, never blocks, safe on any thread.
    func windowTitle(forPid pid: pid_t) -> String {
        guard let list = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return "" }

        return list
            .filter { ($0[kCGWindowOwnerPID as String] as? pid_t) == pid }
            .sorted { ($0[kCGWindowLayer as String] as? Int ?? 0) < ($1[kCGWindowLayer as String] as? Int ?? 0) }
            .compactMap { $0[kCGWindowName as String] as? String }
            .first { !$0.isEmpty } ?? ""
    }

    private func getWindowTitle(for app: NSRunningApplication) -> String {
        windowTitle(forPid: app.processIdentifier)
    }

    func getOpenWindows() -> [AppInfo] {
        var result: [AppInfo] = []

        let runningApps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular
        }

        for app in runningApps {
            let windowTitle = getWindowTitle(for: app)
            result.append(AppInfo(
                name: app.localizedName ?? "Unknown",
                bundleId: app.bundleIdentifier,
                windowTitle: windowTitle,
                pid: app.processIdentifier
            ))
        }

        return result
    }

    func observeAppChanges(_ handler: @escaping (AppInfo) -> Void) -> NSObjectProtocol {
        return NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self = self else { return }
            let info = self.getCurrentApp()
            handler(info)
        }
    }
}
