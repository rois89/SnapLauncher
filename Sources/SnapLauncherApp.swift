//
//  SnapLauncherApp.swift
//  SnapLauncher
//
//  Entry point. This uses the SwiftUI app lifecycle only as a thin shell:
//  @NSApplicationDelegateAdaptor hands everything real to AppDelegate, which
//  builds the menu bar (NSStatusItem) UI with AppKit. The `Settings` scene
//  below never shows a window by itself; it exists only because a SwiftUI
//  App needs at least one Scene. Our real "settings window" (added in a
//  later stage) will be opened manually by AppDelegate.
//

import SwiftUI

@main
struct SnapLauncherApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
