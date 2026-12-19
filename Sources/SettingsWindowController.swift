//
//  SettingsWindowController.swift
//  SnapLauncher
//
//  Stage 5: Preferences window — pick the app to launch, set the
//  confidence threshold and debounce interval, and retrain on demand.
//

import AppKit
import UniformTypeIdentifiers

final class SettingsWindowController: NSWindowController {

    static func make() -> SettingsWindowController {
        let vc = SettingsViewController()
        let window = NSWindow(contentViewController: vc)
        window.title = "SnapLauncher Preferences"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 460, height: 440))
        window.isReleasedWhenClosed = false
        return SettingsWindowController(window: window)
    }

    func refresh() {
        (contentViewController as? SettingsViewController)?.refresh()
    }
}

final class SettingsViewController: NSViewController {

    private var appNameLabel: NSTextField!
    private var appIconView: NSImageView!
    private var thresholdSlider: NSSlider!
    private var thresholdLabel: NSTextField!
    private var debounceSlider: NSSlider!
    private var debounceLabel: NSTextField!
    private var trainStatusLabel: NSTextField!

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 460, height: 440))
        buildUI()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        refresh()
    }

    private func buildUI() {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.topAnchor),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 0),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor),
        ])

        // -- App to launch --
        let appHeader = NSTextField(labelWithString: "App to launch on snap")
        appHeader.font = .boldSystemFont(ofSize: 13)
        stack.addArrangedSubview(appHeader)

        let appRow = NSStackView()
        appRow.orientation = .horizontal
        appRow.spacing = 10
        appIconView = NSImageView()
        appIconView.widthAnchor.constraint(equalToConstant: 32).isActive = true
        appIconView.heightAnchor.constraint(equalToConstant: 32).isActive = true
        appNameLabel = NSTextField(labelWithString: "No app selected")
        appNameLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 180).isActive = true
        let chooseButton = NSButton(title: "Choose App…", target: self, action: #selector(chooseAppTapped))
        appRow.addArrangedSubview(appIconView)
        appRow.addArrangedSubview(appNameLabel)
        appRow.addArrangedSubview(chooseButton)
        stack.addArrangedSubview(appRow)

        stack.addArrangedSubview(separator())

        // -- Confidence threshold --
        let threshHeader = NSTextField(labelWithString: "Snap confidence threshold")
        threshHeader.font = .boldSystemFont(ofSize: 13)
        stack.addArrangedSubview(threshHeader)

        let threshRow = NSStackView()
        threshRow.orientation = .horizontal
        threshRow.spacing = 10
        thresholdSlider = NSSlider(value: 60, minValue: 30, maxValue: 100, target: self, action: #selector(thresholdChanged))
        thresholdSlider.widthAnchor.constraint(equalToConstant: 260).isActive = true
        thresholdLabel = NSTextField(labelWithString: "60%")
        thresholdLabel.widthAnchor.constraint(equalToConstant: 50).isActive = true
        threshRow.addArrangedSubview(thresholdSlider)
        threshRow.addArrangedSubview(thresholdLabel)
        stack.addArrangedSubview(threshRow)

        let threshHint = NSTextField(wrappingLabelWithString: "Lower catches quieter/weaker snaps but risks more false triggers. Higher is stricter.")
        threshHint.font = .systemFont(ofSize: 11)
        threshHint.textColor = .secondaryLabelColor
        threshHint.widthAnchor.constraint(equalToConstant: 400).isActive = true
        stack.addArrangedSubview(threshHint)

        stack.addArrangedSubview(separator())

        // -- Debounce --
        let debounceHeader = NSTextField(labelWithString: "Minimum time between triggers")
        debounceHeader.font = .boldSystemFont(ofSize: 13)
        stack.addArrangedSubview(debounceHeader)

        let debounceRow = NSStackView()
        debounceRow.orientation = .horizontal
        debounceRow.spacing = 10
        debounceSlider = NSSlider(value: 1.5, minValue: 0.5, maxValue: 5.0, target: self, action: #selector(debounceChanged))
        debounceSlider.widthAnchor.constraint(equalToConstant: 260).isActive = true
        debounceLabel = NSTextField(labelWithString: "1.5s")
        debounceLabel.widthAnchor.constraint(equalToConstant: 50).isActive = true
        debounceRow.addArrangedSubview(debounceSlider)
        debounceRow.addArrangedSubview(debounceLabel)
        stack.addArrangedSubview(debounceRow)

        stack.addArrangedSubview(separator())

        // -- Retrain --
        let trainHeader = NSTextField(labelWithString: "Model")
        trainHeader.font = .boldSystemFont(ofSize: 13)
        stack.addArrangedSubview(trainHeader)

        let trainRow = NSStackView()
        trainRow.orientation = .horizontal
        trainRow.spacing = 10
        let retrainButton = NSButton(title: "Retrain Now", target: self, action: #selector(retrainTapped))
        trainRow.addArrangedSubview(retrainButton)
        stack.addArrangedSubview(trainRow)

        trainStatusLabel = NSTextField(wrappingLabelWithString: "")
        trainStatusLabel.font = .systemFont(ofSize: 11)
        trainStatusLabel.textColor = .secondaryLabelColor
        trainStatusLabel.widthAnchor.constraint(equalToConstant: 400).isActive = true
        stack.addArrangedSubview(trainStatusLabel)
    }

    private func separator() -> NSBox {
        let box = NSBox()
        box.boxType = .separator
        box.widthAnchor.constraint(equalToConstant: 400).isActive = true
        return box
    }

    func refresh() {
        if let url = AppSettings.targetAppURL, FileManager.default.fileExists(atPath: url.path) {
            appNameLabel.stringValue = url.deletingPathExtension().lastPathComponent
            appIconView.image = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            appNameLabel.stringValue = "No app selected"
            appIconView.image = nil
        }

        let thresholdPercent = AppSettings.confidenceThreshold * 100
        thresholdSlider.doubleValue = thresholdPercent
        thresholdLabel.stringValue = "\(Int(thresholdPercent))%"

        debounceSlider.doubleValue = AppSettings.debounceInterval
        debounceLabel.stringValue = String(format: "%.1fs", AppSettings.debounceInterval)
    }

    @objc private func chooseAppTapped() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let url = panel.url {
            AppSettings.targetAppURL = url
            refresh()
        }
    }

    @objc private func thresholdChanged() {
        let percent = thresholdSlider.doubleValue
        thresholdLabel.stringValue = "\(Int(percent))%"
        AppSettings.confidenceThreshold = percent / 100.0
    }

    @objc private func debounceChanged() {
        let value = debounceSlider.doubleValue
        debounceLabel.stringValue = String(format: "%.1fs", value)
        AppSettings.debounceInterval = value
    }

    @objc private func retrainTapped() {
        guard let scriptURL = resolveTrainScriptURL() else { return }
        trainStatusLabel.stringValue = "Training… this can take anywhere from a few seconds to a few minutes."

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [scriptURL.path]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        process.terminationHandler = { proc in
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""
            DispatchQueue.main.async { [weak self] in
                self?.trainStatusLabel.stringValue = proc.terminationStatus == 0
                    ? "Training finished successfully. (Restart background listening to pick up the new model.)"
                    : "Training failed, check Terminal for details."
                print(output)
            }
        }

        do {
            try process.run()
        } catch {
            trainStatusLabel.stringValue = "Couldn't start training: \(error.localizedDescription)"
        }
    }

    private func resolveTrainScriptURL() -> URL? {
        if let saved = AppSettings.trainScriptPath, FileManager.default.fileExists(atPath: saved) {
            return URL(fileURLWithPath: saved)
        }
        let panel = NSOpenPanel()
        panel.message = "Locate train.sh (in the Training folder of the SnapLauncher project)"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            AppSettings.trainScriptPath = url.path
            return url
        }
        return nil
    }
}
