//
//  ClipRecorder.swift
//  SnapLauncher
//
//  Stage 2: records live microphone audio straight to a .wav file, either
//  for a bounded duration (speech/ambient) or until stopped (snap, where
//  the caller stops it shortly after the snap sound). Deliberately
//  separate from MicrophoneMonitor (stage 1's level meter): each call
//  creates its own fresh AVAudioEngine instance so the two features don't
//  share state, even though both ultimately read the same hardware input.
//

import AVFoundation

final class ClipRecorder {

    private var engine: AVAudioEngine?
    private var audioFile: AVAudioFile?
    private(set) var isRecording = false

    var onError: ((Error) -> Void)?

    /// Starts recording to `url`. If `maxDuration` is set, recording stops
    /// itself automatically after that many seconds and calls `onFinished`.
    /// If nil, the caller must call `stop()` manually.
    func start(to url: URL, maxDuration: TimeInterval? = nil, onFinished: (() -> Void)? = nil) {
        guard !isRecording else { return }

        let engine = AVAudioEngine()
        self.engine = engine
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        do {
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            audioFile = file

            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                guard let self = self, let file = self.audioFile else { return }
                try? file.write(from: buffer)
            }

            try engine.start()
            isRecording = true

            if let maxDuration = maxDuration {
                DispatchQueue.main.asyncAfter(deadline: .now() + maxDuration) { [weak self] in
                    self?.stop()
                    onFinished?()
                }
            }
        } catch {
            engine.inputNode.removeTap(onBus: 0)
            self.engine = nil
            onError?(error)
        }
    }

    func stop() {
        guard isRecording, let engine = engine else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        audioFile = nil
        self.engine = nil
        isRecording = false
    }
}
