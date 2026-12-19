//
//  AudioPermissionManager.swift
//  SnapLauncher
//
//  Wraps microphone (TCC) permission check/request.
//
//  API note (verify against current Apple docs if this misbehaves on your
//  Xcode/macOS version): AVCaptureDevice.authorizationStatus(for:) and
//  AVCaptureDevice.requestAccess(for:completionHandler:) are the AVFoundation
//  APIs Apple documents for this on macOS (confirmed current as of writing
//  this). There is a newer AVAudioApplication.requestRecordPermission API in
//  AVFAudio, but it is primarily documented for iOS; AVCaptureDevice is the
//  one Apple's own macOS sample code and forum guidance use, so that's what
//  this stage uses. If you hit trouble, that's the first thing worth
//  double-checking in Xcode's quick help / current docs.
//

import AVFoundation
import AppKit
import Foundation

enum MicPermissionStatus {
    case authorized
    case denied
    case restricted
    case notDetermined
}

final class AudioPermissionManager {

    static func currentStatus() -> MicPermissionStatus {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return .authorized
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        case .notDetermined:
            return .notDetermined
        @unknown default:
            return .denied
        }
    }

    /// Triggers the system permission prompt if status is not yet determined.
    /// Completion is called on the main queue.
    static func requestAccess(completion: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .audio) { granted in
            DispatchQueue.main.async {
                completion(granted)
            }
        }
    }

    /// Opens System Settings > Privacy & Security > Microphone, for the case
    /// where the user previously denied access and we can't re-prompt
    /// programmatically (macOS only shows the system dialog once).
    static func openSystemSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}
