//
//  TrainingWindowController.swift
//  SnapLauncher
//
//  Stage 2: the "Voice & Snap Training…" window. One section per class
//  (Snap, Speech, Ambient), each with instructions, a record button, a
//  live clip count, and a way to clear and re-record that class. This
//  stage only captures and stores labeled audio; it does not train
//  anything yet (that's stage 3).
//

import AppKit

final class TrainingWindowController: NSWindowController {

    static func make() -> TrainingWindowController {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 540, height: 520),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Voice & Snap Training"
        window.center()
        window.isReleasedWhenClosed = false

        let controller = TrainingWindowController(window: window)
        let contentVC = TrainingViewController()
        window.contentViewController = contentVC
        controller.contentVC = contentVC
        return controller
    }

    private var contentVC: TrainingViewController?

    func refresh() {
        contentVC?.refreshCounts()
    }
}

final class TrainingViewController: NSViewController {

    private var rows: [TrainingClass: ClassRowView] = [:]

    override func loadView() {
        let wrapper = NSView(frame: NSRect(x: 0, y: 0, width: 540, height: 520))

        let container = NSStackView()
        container.orientation = .vertical
        container.alignment = .leading
        container.spacing = 18
        container.translatesAutoresizingMaskIntoConstraints = false

        let header = NSTextField(wrappingLabelWithString:
            "Record samples for each class below. You can add more takes or clear and re-record a class at any time. This only saves audio; nothing is trained yet.")
        header.font = .systemFont(ofSize: 12)
        header.textColor = .secondaryLabelColor
        header.preferredMaxLayoutWidth = 480
        container.addArrangedSubview(header)

        for trainingClass in TrainingClass.allCases {
            let row = ClassRowView(trainingClass: trainingClass)
            rows[trainingClass] = row
            container.addArrangedSubview(row)
            row.widthAnchor.constraint(equalToConstant: 480).isActive = true
        }

        wrapper.addSubview(container)
        NSLayoutConstraint.activate([
            container.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 24),
            container.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -24),
            container.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: 24),
        ])

        view = wrapper
    }

    func refreshCounts() {
        rows.values.forEach { $0.refreshCount() }
    }
}

final class ClassRowView: NSStackView {

    private let trainingClass: TrainingClass
    private let recorder = ClipRecorder()

    private let countLabel = NSTextField(labelWithString: "")
    private let statusLabel = NSTextField(labelWithString: "")
    private let recordButton: NSButton
    private let clearButton: NSButton

    init(trainingClass: TrainingClass) {
        self.trainingClass = trainingClass
        recordButton = NSButton(
            title: trainingClass == .snap ? "Record One Snap" : "Start Recording (15s)",
            target: nil,
            action: nil
        )
        clearButton = NSButton(title: "Clear All", target: nil, action: nil)
        super.init(frame: .zero)

        orientation = .vertical
        alignment = .leading
        spacing = 4
        translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = NSTextField(labelWithString: trainingClass.rawValue)
        titleLabel.font = .boldSystemFont(ofSize: 14)
        addArrangedSubview(titleLabel)

        let instructionLabel = NSTextField(wrappingLabelWithString: trainingClass.instructionText)
        instructionLabel.font = .systemFont(ofSize: 11)
        instructionLabel.textColor = .secondaryLabelColor
        instructionLabel.preferredMaxLayoutWidth = 480
        addArrangedSubview(instructionLabel)

        let buttonRow = NSStackView(views: [recordButton, clearButton])
        buttonRow.orientation = .horizontal
        buttonRow.spacing = 10
        addArrangedSubview(buttonRow)

        addArrangedSubview(countLabel)
        addArrangedSubview(statusLabel)
        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.textColor = .tertiaryLabelColor

        recordButton.target = self
        recordButton.action = #selector(recordTapped)
        clearButton.target = self
        clearButton.action = #selector(clearTapped)

        recorder.onError = { [weak self] error in
            self?.statusLabel.stringValue = "Error: \(error.localizedDescription)"
            self?.recordButton.isEnabled = true
        }

        refreshCount()

        // Thin separator under each class block.
        let divider = NSBox()
        divider.boxType = .separator
        addArrangedSubview(divider)
        divider.widthAnchor.constraint(equalToConstant: 480).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func refreshCount() {
        let count = TrainingDataStore.shared.count(for: trainingClass)
        countLabel.stringValue = "\(count) clip\(count == 1 ? "" : "s") recorded"
    }

    @objc private func recordTapped() {
        switch trainingClass {
        case .snap:
            recordSnap()
        case .speech, .ambient:
            toggleTimedRecording()
        }
    }

    private func recordSnap() {
        guard !recorder.isRecording else { return }
        let url = TrainingDataStore.shared.nextClipURL(for: .snap)
        statusLabel.stringValue = "Recording… snap now"
        recordButton.isEnabled = false
        recorder.start(to: url, maxDuration: 1.2) { [weak self] in
            guard let self = self else { return }
            self.statusLabel.stringValue = "Saved."
            self.recordButton.isEnabled = true
            self.refreshCount()
        }
    }

    private func toggleTimedRecording() {
        if recorder.isRecording {
            recorder.stop()
            recordButton.title = "Start Recording (15s)"
            statusLabel.stringValue = "Stopped early, saved what was captured."
            refreshCount()
        } else {
            let url = TrainingDataStore.shared.nextClipURL(for: trainingClass)
            recordButton.title = "Recording… (click to stop early)"
            statusLabel.stringValue = "Recording…"
            recorder.start(to: url, maxDuration: 15) { [weak self] in
                guard let self = self else { return }
                self.recordButton.title = "Start Recording (15s)"
                self.statusLabel.stringValue = "Saved."
                self.refreshCount()
            }
        }
    }

    @objc private func clearTapped() {
        let alert = NSAlert()
        alert.messageText = "Clear all \(trainingClass.rawValue) clips?"
        alert.informativeText = "This deletes every recorded clip for this class. This can't be undone."
        alert.addButton(withTitle: "Clear")
        alert.addButton(withTitle: "Cancel")
        alert.alertStyle = .warning
        if alert.runModal() == .alertFirstButtonReturn {
            TrainingDataStore.shared.deleteAll(for: trainingClass)
            refreshCount()
            statusLabel.stringValue = "Cleared."
        }
    }
}
