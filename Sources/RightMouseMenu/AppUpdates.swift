import Combine
import Sparkle
import SwiftUI

@MainActor
final class AppUpdates: ObservableObject {
    @Published private(set) var automaticallyChecks = false
    @Published private(set) var canCheck = false

    private let updater: SPUUpdater
    private var observations: [NSKeyValueObservation] = []
    private var startError: Error?

    init() {
        let driver = UpdateUserDriver(hostBundle: .main, delegate: nil)
        updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: driver, delegate: nil)
        driver.updater = updater
    }

    func start() {
        do {
            try updater.start()
        } catch {
            startError = error
        }
        observations = [
            updater.observe(\.automaticallyChecksForUpdates, options: [.initial, .new]) { [weak self] updater, _ in
                MainActor.assumeIsolated { self?.automaticallyChecks = updater.automaticallyChecksForUpdates }
            },
            updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] updater, _ in
                MainActor.assumeIsolated { self?.canCheck = updater.canCheckForUpdates || self?.startError != nil }
            }
        ]
    }

    func setAutomaticallyChecks(_ enabled: Bool) {
        updater.automaticallyChecksForUpdates = enabled
    }

    func check() {
        NSApp.activate()
        if let startError {
            NSAlert(error: startError).runModal()
        } else if updater.canCheckForUpdates {
            updater.checkForUpdates()
        }
    }
}

@MainActor
private final class UpdateUserDriver: SPUStandardUserDriver {
    weak var updater: SPUUpdater?
    private var updateAlert: NSAlert?

    private func localized(_ key: String) -> String {
        SharedSettings.localized(key, language: SharedSettings.defaults.string(forKey: "language") ?? "System")
    }

    override func showUpdateFound(with item: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        // Close Sparkle's checking window before showing the custom version prompt.
        super.dismissUpdateInstallation()
        guard !item.isInformationOnlyUpdate, state.stage != .installing else {
            super.showUpdateFound(with: item, state: state, reply: reply)
            return
        }

        let alert = NSAlert()
        alert.messageText = String(format: localized("Version %@ is available"), item.displayVersionString)
        alert.informativeText = localized("You can turn automatic update checks back on in About.")
        alert.addButton(withTitle: localized("Install Update"))
        alert.addButton(withTitle: localized("Later")).keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: localized("Skip This Version"))

        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 370, height: 112))
        scrollView.borderType = .bezelBorder
        scrollView.hasVerticalScroller = true
        let notes = NSTextView(frame: scrollView.bounds)
        notes.isEditable = false
        notes.isVerticallyResizable = true
        notes.autoresizingMask = [.width]
        notes.textContainer?.widthTracksTextView = true
        notes.textContainerInset = NSSize(width: 8, height: 8)
        notes.font = .systemFont(ofSize: NSFont.systemFontSize)
        // The release script embeds signed plain-text notes directly in the appcast.
        notes.string = item.itemDescription ?? localized("No release notes are available.")
        scrollView.documentView = notes

        let checkbox = NSButton(checkboxWithTitle: localized("Stop checking for updates automatically"), target: nil, action: nil)
        checkbox.state = updater?.automaticallyChecksForUpdates == false ? .on : .off
        checkbox.isEnabled = updater?.automaticallyChecksForUpdates == true
        let accessory = NSStackView(views: [scrollView, checkbox])
        accessory.orientation = .vertical
        accessory.alignment = .leading
        accessory.spacing = 10
        scrollView.widthAnchor.constraint(equalToConstant: 370).isActive = true
        scrollView.heightAnchor.constraint(equalToConstant: 112).isActive = true
        accessory.frame.size = accessory.fittingSize
        alert.accessoryView = accessory

        updateAlert = alert
        // Return to Sparkle before entering AppKit's modal event loop.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.updateAlert === alert else { return }
            NSApp.activate()
            let response = alert.runModal()
            guard self.updateAlert === alert else { return }
            self.updateAlert = nil
            if checkbox.state == .on, self.updater?.automaticallyChecksForUpdates == true {
                self.updater?.automaticallyChecksForUpdates = false
            }
            switch response {
            case .alertFirstButtonReturn: reply(.install)
            case .alertThirdButtonReturn: reply(.skip)
            default: reply(.dismiss)
            }
        }
    }

    override func showUpdateInFocus() {
        if let updateAlert {
            NSApp.activate()
            updateAlert.window.makeKeyAndOrderFront(nil)
        } else {
            super.showUpdateInFocus()
        }
    }

    override func dismissUpdateInstallation() {
        if let updateAlert {
            self.updateAlert = nil
            if NSApp.modalWindow === updateAlert.window {
                NSApp.abortModal()
                updateAlert.window.orderOut(nil)
            }
        }
        super.dismissUpdateInstallation()
    }
}
