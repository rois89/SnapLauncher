//
//  AppSettings.swift
//  SnapLauncher
//
//  Stage 5: persisted user settings. Plain UserDefaults wrapper, no
//  need for anything fancier in a single-user personal app.
//

import Foundation

enum AppSettings {
    private static let defaults = UserDefaults.standard

    private enum Keys {
        static let targetAppPath = "SnapLauncher.targetAppPath"
        static let confidenceThreshold = "SnapLauncher.confidenceThreshold"
        static let debounceInterval = "SnapLauncher.debounceInterval"
        static let backgroundListeningEnabled = "SnapLauncher.backgroundListeningEnabled"
        static let trainScriptPath = "SnapLauncher.trainScriptPath"
    }

    /// The app that gets launched on a confident snap. Defaults to the
    /// Claude desktop app if it's found in the usual place, but the user
    /// can point this at anything via Preferences.
    static var targetAppURL: URL? {
        get {
            if let path = defaults.string(forKey: Keys.targetAppPath) {
                return URL(fileURLWithPath: path)
            }
            return defaultClaudeAppURL()
        }
        set {
            defaults.set(newValue?.path, forKey: Keys.targetAppPath)
        }
    }

    /// 0...1. Only a "Snap" classification at or above this confidence
    /// triggers a launch.
    static var confidenceThreshold: Double {
        get {
            let stored = defaults.double(forKey: Keys.confidenceThreshold)
            return stored == 0 ? 0.6 : stored
        }
        set { defaults.set(newValue, forKey: Keys.confidenceThreshold) }
    }

    /// Minimum seconds between two triggers, so one snap doesn't fire
    /// several launches across consecutive analysis buffers.
    static var debounceInterval: TimeInterval {
        get {
            let stored = defaults.double(forKey: Keys.debounceInterval)
            return stored == 0 ? 1.5 : stored
        }
        set { defaults.set(newValue, forKey: Keys.debounceInterval) }
    }

    /// Master on/off switch, persisted so it can auto-resume next launch.
    static var backgroundListeningEnabled: Bool {
        get { defaults.bool(forKey: Keys.backgroundListeningEnabled) }
        set { defaults.set(newValue, forKey: Keys.backgroundListeningEnabled) }
    }

    /// Path to Training/train.sh, remembered after the user locates it once.
    static var trainScriptPath: String? {
        get { defaults.string(forKey: Keys.trainScriptPath) }
        set { defaults.set(newValue, forKey: Keys.trainScriptPath) }
    }

    private static func defaultClaudeAppURL() -> URL? {
        let candidates = [
            "/Applications/Claude.app",
            "\(NSHomeDirectory())/Applications/Claude.app"
        ]
        for path in candidates where FileManager.default.fileExists(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        return nil
    }
}
