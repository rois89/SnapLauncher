//
//  AppDelegate.swift
//  SnapLauncher
//
//  Stage 1: menu bar shell + microphone permission flow + live level test.
//  Stage 2: "Voice & Snap Training…" window for recording labeled clips.
//  Stage 4: live detection using the trained model.
//  Stage 5: the detection loop now actually triggers launching the chosen
//  app, gated by confidence threshold + debounce, with a Preferences
//  window to configure the app, threshold, debounce, and retraining.
//
//  Trigger logic lives in handleDetection(_:) below: a launch only
//  happens when the TOP classification is "Snap" at or above the
//  configured threshold. If speech or ambient noise classifies higher
//  for a given buffer, nothing happens, so overlapping speech/ambient
//  is rejected by construction rather than as a separate check.
//

import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem!
    private let monitor = MicrophoneMonitor()
    private let snapDetector = SnapDetector()
    private var trainingWindowController: TrainingWindowController?
    private var settingsWindowController: SettingsWindowController?

    private var lastTriggerTime: Date = .distantPast

    // Menu items we need to update dynamically.
    private var permissionStatusItem: NSMenuItem!
    private var grantAccessItem: NSMenuItem!
    private var testMicItem: NSMenuItem!
    private var listeningToggleItem: NSMenuItem!
    private var detectionResultItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // No Dock icon / app switcher entry. (Also set via LSUIElement in
        // Info.plist; setting it here too is harmless belt-and-suspenders.)
        NSApp.setActivationPolicy(.accessory)

        setUpStatusItem()
        setUpMonitorCallbacks()
        setUpDetectorCallbacks()
        refreshPermissionUI()

        // Resume background listening automatically if it was on last time
        // and we already have mic permission (don't prompt at launch).
        if AppSettings.backgroundListeningEnabled,
           AudioPermissionManager.currentStatus() == .authorized {
            startListening()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
        snapDetector.stop()
    }

    // MARK: - Status item / menu

    private func setUpStatusItem() {
        // IMPORTANT: .squareLength locks this to a fixed icon-only width,
        // which silently clips any title text we set later (that was the
        // bug: level updates were happening, just with no room to show).
        // .variableLength lets the button grow to fit icon + level text.
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "ear", accessibilityDescription: "SnapLauncher")
            button.image?.isTemplate = true
            button.imagePosition = .imageLeft
        }

        let menu = NSMenu()
        menu.delegate = self

        permissionStatusItem = NSMenuItem(title: "Microphone: checking…", action: nil, keyEquivalent: "")
        permissionStatusItem.isEnabled = false
        menu.addItem(permissionStatusItem)

        grantAccessItem = NSMenuItem(title: "Grant Microphone Access…", action: #selector(grantAccessTapped), keyEquivalent: "")
        grantAccessItem.target = self
        menu.addItem(grantAccessItem)

        menu.addItem(.separator())

        testMicItem = NSMenuItem(title: "Start Microphone Test", action: #selector(toggleMicTest), keyEquivalent: "")
        testMicItem.target = self
        menu.addItem(testMicItem)

        let levelHintItem = NSMenuItem(
            title: "While testing, the status bar icon shows a live level bar.\nTalk, clap, or snap near the mic and watch it move.",
            action: nil,
            keyEquivalent: ""
        )
        levelHintItem.isEnabled = false
        menu.addItem(levelHintItem)

        menu.addItem(.separator())

        let trainingItem = NSMenuItem(title: "Voice & Snap Training…", action: #selector(openTrainingTapped), keyEquivalent: "")
        trainingItem.target = self
        menu.addItem(trainingItem)

        menu.addItem(.separator())

        listeningToggleItem = NSMenuItem(title: "Start Background Listening", action: #selector(toggleListening), keyEquivalent: "")
        listeningToggleItem.target = self
        menu.addItem(listeningToggleItem)

        detectionResultItem = NSMenuItem(title: "Last detection: —", action: nil, keyEquivalent: "")
        detectionResultItem.isEnabled = false
        menu.addItem(detectionResultItem)

        let detectionHintItem = NSMenuItem(
            title: "When on, a confident snap launches your chosen app.\nConfigure which app, and how sensitive, in Preferences.",
            action: nil,
            keyEquivalent: ""
        )
        detectionHintItem.isEnabled = false
        menu.addItem(detectionHintItem)

        menu.addItem(.separator())

        let prefsItem = NSMenuItem(title: "Preferences…", action: #selector(openPreferencesTapped), keyEquivalent: ",")
        prefsItem.target = self
        menu.addItem(prefsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit SnapLauncher", action: #selector(quitTapped), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func setUpMonitorCallbacks() {
        monitor.onLevel = { [weak self] level in
            self?.updateStatusBarLevel(level)
        }
        monitor.onError = { [weak self] error in
            self?.showAlert(
                title: "Couldn't start microphone capture",
                message: error.localizedDescription
            )
            self?.testMicItem.title = "Start Microphone Test"
        }
    }

    private func setUpDetectorCallbacks() {
        snapDetector.onDetection = { [weak self] detection in
            self?.handleDetection(detection)
        }
        snapDetector.onError = { [weak self] error in
            guard let self = self else { return }
            self.showAlert(title: "Snap detection error", message: error.localizedDescription)
            self.listeningToggleItem.title = "Start Background Listening"
            AppSettings.backgroundListeningEnabled = false
        }
    }

    // MARK: - Detection -> trigger logic (stage 5)

    private func handleDetection(_ detection: SnapDetector.Detection) {
        let percent = Int((detection.confidence * 100).rounded())
        detectionResultItem.title = "Last detection: \(detection.label) (\(percent)%)"

        // Only "Snap" can ever trigger anything. If speech or ambient
        // noise is the top classification for this buffer, we stop right
        // here, that's the "rejection of overlapping speech/ambient"
        // requirement, satisfied by only acting on the winning label.
        guard detection.label == "Snap" else { return }
        guard detection.confidence >= AppSettings.confidenceThreshold else { return }

        let now = Date()
        guard now.timeIntervalSince(lastTriggerTime) >= AppSettings.debounceInterval else { return }
        lastTriggerTime = now

        launchTargetApp()
    }

    private func launchTargetApp() {
        guard let appURL = AppSettings.targetAppURL, FileManager.default.fileExists(atPath: appURL.path) else {
            showAlert(title: "No app selected", message: "Choose an app to launch in Preferences first.")
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { [weak self] _, error in
            guard let error = error else { return }
            DispatchQueue.main.async {
                self?.showAlert(title: "Couldn't launch app", message: error.localizedDescription)
            }
        }
    }

    // MARK: - Permission UI

    private func refreshPermissionUI() {
        switch AudioPermissionManager.currentStatus() {
        case .authorized:
            permissionStatusItem.title = "Microphone: Authorized"
            grantAccessItem.title = "Microphone Access Granted"
            grantAccessItem.isEnabled = false
            testMicItem.isEnabled = true
        case .notDetermined:
            permissionStatusItem.title = "Microphone: Not Requested Yet"
            grantAccessItem.title = "Grant Microphone Access…"
            grantAccessItem.isEnabled = true
            testMicItem.isEnabled = false
        case .denied:
            permissionStatusItem.title = "Microphone: Access Denied"
            grantAccessItem.title = "Open System Settings…"
            grantAccessItem.isEnabled = true
            testMicItem.isEnabled = false
        case .restricted:
            permissionStatusItem.title = "Microphone: Restricted (parental/MDM controls)"
            grantAccessItem.title = "Open System Settings…"
            grantAccessItem.isEnabled = true
            testMicItem.isEnabled = false
        }
    }

    @objc private func grantAccessTapped() {
        switch AudioPermissionManager.currentStatus() {
        case .notDetermined:
            AudioPermissionManager.requestAccess { [weak self] _ in
                self?.refreshPermissionUI()
            }
        case .denied, .restricted:
            AudioPermissionManager.openSystemSettings()
        case .authorized:
            break
        }
    }

    // MARK: - Mic test

    @objc private func toggleMicTest() {
        if monitor.isRunning {
            monitor.stop()
            testMicItem.title = "Start Microphone Test"
            resetStatusBarIcon()
        } else {
            monitor.start()
            if monitor.isRunning {
                testMicItem.title = "Stop Microphone Test"
            }
        }
    }

    private func resetStatusBarIcon() {
        statusItem.button?.title = ""
    }

    /// Renders level (0...1) as a tiny block-character bar next to the menu
    /// bar icon, so you get a live visual without needing the menu open.
    private func updateStatusBarLevel(_ level: Float) {
        let bars = "▁▂▃▄▅▆▇█"
        let index = min(bars.count - 1, max(0, Int(level * Float(bars.count - 1))))
        let char = bars[bars.index(bars.startIndex, offsetBy: index)]
        statusItem.button?.title = " \(char)"
    }

    // MARK: - Training window

    @objc private func openTrainingTapped() {
        if trainingWindowController == nil {
            trainingWindowController = TrainingWindowController.make()
        }
        trainingWindowController?.refresh()
        NSApp.activate(ignoringOtherApps: true)
        trainingWindowController?.showWindow(nil)
        trainingWindowController?.window?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Preferences window

    @objc private func openPreferencesTapped() {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController.make()
        }
        settingsWindowController?.refresh()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindowController?.showWindow(nil)
        settingsWindowController?.window?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Background listening (stage 5)

    @objc private func toggleListening() {
        if snapDetector.isRunning {
            stopListening()
        } else {
            guard SnapDetector.modelExists else {
                showAlert(
                    title: "No trained model yet",
                    message: "Run Training/train.sh (or use Retrain Now in Preferences) first."
                )
                return
            }
            startListening()
        }
    }

    private func startListening() {
        listeningToggleItem.title = "Starting…"
        snapDetector.start()
        AppSettings.backgroundListeningEnabled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self = self else { return }
            self.listeningToggleItem.title = self.snapDetector.isRunning
                ? "Stop Background Listening"
                : "Start Background Listening"
        }
    }

    private func stopListening() {
        snapDetector.stop()
        listeningToggleItem.title = "Start Background Listening"
        detectionResultItem.title = "Last detection: —"
        AppSettings.backgroundListeningEnabled = false
    }

    // MARK: - Misc

    @objc private func quitTapped() {
        NSApp.terminate(nil)
    }

    private func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }
}

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        // Refresh in case permission status changed since last time (e.g.
        // you granted it from System Settings while the app was running).
        refreshPermissionUI()
        if snapDetector.isRunning {
            listeningToggleItem.title = "Stop Background Listening"
        }
    }
}
