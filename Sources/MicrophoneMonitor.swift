//
//  MicrophoneMonitor.swift
//  SnapLauncher
//
//  Stage 1 scope only: prove we can actually capture live microphone audio
//  with AVAudioEngine, and surface a simple running level so you can SEE
//  (not just assume) that the tap is receiving real samples. This is not
//  the snap detector yet; it's the plumbing the later classifier stage
//  will replace/extend.
//
//  API note: AVAudioEngine + installTap(onBus:bufferSize:format:block:) on
//  inputNode is the standard, current way to pull live mic audio on macOS.
//  Worth a quick check against current docs if Xcode flags anything here,
//  since engine/node APIs have had minor signature changes across OS
//  versions before.
//

import AVFoundation

final class MicrophoneMonitor {

    private let engine = AVAudioEngine()
    private(set) var isRunning = false

    /// Called frequently (roughly every buffer, ~tens of times per second)
    /// with a 0...1 ish level. Always delivered on the main thread.
    var onLevel: ((Float) -> Void)?

    /// Called once if starting the engine throws, so the UI can show a real
    /// error instead of silently doing nothing.
    var onError: ((Error) -> Void)?

    func start() {
        guard !isRunning else { return }

        let inputNode = engine.inputNode
        // Use the input node's own output format so we don't force a sample
        // rate / channel count mismatch with whatever mic is selected.
        let format = inputNode.outputFormat(forBus: 0)

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            guard let self = self else { return }
            let level = Self.dbLevel(of: buffer)
            DispatchQueue.main.async {
                self.onLevel?(level)
            }
        }

        do {
            try engine.start()
            isRunning = true
        } catch {
            inputNode.removeTap(onBus: 0)
            onError?(error)
        }
    }

    func stop() {
        guard isRunning else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isRunning = false
    }

    /// Root-mean-square of the first channel, mapped onto a roughly
    /// decibel-like 0...1 scale instead of a raw linear scale.
    ///
    /// A plain linear RMS (old version: rms * 12) badly undersells anything
    /// that isn't right next to the mic, since quiet/far sounds have a tiny
    /// linear RMS value. Human hearing, and real sound meters, work on a
    /// logarithmic (dB) scale instead, so normal speaking distance should
    /// actually move this needle.
    ///
    /// This is still just a rough visual check, not the real snap detector.
    /// The actual classifier stage (Sound Analysis / Create ML, later) works
    /// on trained frequency-domain features, not a simple amplitude average,
    /// so it should be meaningfully more robust at distance than this meter.
    private static func dbLevel(of buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData else { return 0 }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return 0 }

        let samples = channelData[0]
        var sum: Float = 0
        for i in 0..<frameLength {
            let sample = samples[i]
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(frameLength))

        // Convert to dBFS (0 dB = full scale, very negative = silence),
        // then map a practical window of that range onto 0...1.
        // -55 dB roughly covers normal room conversation at a meter or two;
        // 0 dB is a loud, close sound. Tune these two numbers later if the
        // real snap/speech recordings suggest a better window.
        let minDb: Float = -55
        let maxDb: Float = 0
        let db = 20 * log10(max(rms, 0.0000003)) // floor avoids log10(0) = -inf

        let scaled = (db - minDb) / (maxDb - minDb)
        return min(max(scaled, 0), 1)
    }
}
