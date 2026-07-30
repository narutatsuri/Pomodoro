import SwiftUI

enum AppAssets {
    /// The original build's tomato glyph, carried over from its Resources folder.
    static let menuBarIcon: NSImage = {
        let image = NSImage(named: "MenuBarIcon")
            ?? NSImage(systemSymbolName: "timer", accessibilityDescription: "Pomodoro")!
        image.isTemplate = true
        image.size = NSSize(width: 15, height: 15)
        return image
    }()
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            let timer = TimerManager.shared
            let overlay = OverlayController.shared

            timer.onBreakStarted = { overlay.show(.breakRunning) }
            timer.onWorkPrompt = { overlay.show(.workPrompt) }

            overlay.onStartWork = { overlay.hide(); timer.startWork() }
            overlay.onSkipToWork = { overlay.hide(); timer.skipBreakAndStartWork() }
            overlay.onClose = { overlay.hide() }
        }
    }
}

@main
struct PomodoroApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var timer = TimerManager.shared

    var body: some Scene {
        MenuBarExtra {
            PanelView()
        } label: {
            HStack(spacing: 3) {
                Image(nsImage: AppAssets.menuBarIcon)
                if timer.isRunning {
                    Text(timer.timeString)
                        .font(.system(size: 12).monospacedDigit())
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
