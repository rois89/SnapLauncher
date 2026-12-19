//
//  SnapDetector.swift
//  SnapLauncher
//
//  Stage 4: real-time detection loop. Loads the trained SnapClassifier
//  model (produced by Training/train.swift, stage 3) and runs it against
//  live microphone audio using SoundAnalysis (SNAudioStreamAnalyzer +
//  SNClassifySoundRequest), reporting whatever class it's most confident
//  about moment to moment.
//
//  This stage deliberately does NOT do any thresholding, debouncing, or
//  app-launching yet, it just surfaces raw detections so we can see how
//  the model actually behaves on live audio before wiring trigger logic
//  (that's stage 5). Separate AVAudioEngine instance again, same reasoning
//  as ClipRecorder: keep each feature's audio plumbing independent.
//

import Foundation
import CoreML
import SoundAnalysis
import AVFoundation

final class SnapDetector: NSObject {

    struct Detection {
        let label: String
        let confidence: Double
    }

    private var engine: AVAudioEngine?
    private var streamAnalyzer: SNAudioStreamAnalyzer?
    private let analysisQueue = DispatchQueue(label: "com.snaplauncher.analysis")

    var onDetection: ((Detection) -> Void)?
    var onError: ((Error) -> Void)?

    private(set) var isRunning = false

    static var modelURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("SnapLauncher/SnapClassifier.mlmodel")
    }

    static var modelExists: Bool {
        FileManager.default.fileExists(atPath: modelURL.path)
    }

    func start() {
        guard !isRunning else { return }
        guard SnapDetector.modelExists else {
            onError?(NSError(
                domain: "SnapDetector",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "No trained model found yet at \(SnapDetector.modelURL.path). Run Training/train.sh first."]
            ))
            return
        }

        // Compiling can take a moment; keep it off the UI thread.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            do {
                let compiledURL = try MLModel.compileModel(at: SnapDetector.modelURL)
                let model = try MLModel(contentsOf: compiledURL)
                let request = try SNClassifySoundRequest(mlModel: model)

                DispatchQueue.main.async {
                    self.startEngine(with: request)
                }
            } catch {
                DispatchQueue.main.async {
                    self.onError?(error)
                }
            }
        }
    }

    private func startEngine(with request: SNClassifySoundRequest) {
        guard !isRunning else { return }

        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        let analyzer = SNAudioStreamAnalyzer(format: format)

        do {
            try analyzer.add(request, withObserver: self)
        } catch {
            onError?(error)
            return
        }

        self.engine = engine
        self.streamAnalyzer = analyzer

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, when in
            guard let self = self else { return }
            self.analysisQueue.async {
                self.streamAnalyzer?.analyze(buffer, atAudioFramePosition: when.sampleTime)
            }
        }

        do {
            try engine.start()
            isRunning = true
        } catch {
            inputNode.removeTap(onBus: 0)
            self.engine = nil
            self.streamAnalyzer = nil
            onError?(error)
        }
    }

    func stop() {
        guard isRunning else { return }
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        streamAnalyzer?.removeAllRequests()
        engine = nil
        streamAnalyzer = nil
        isRunning = false
    }
}

extension SnapDetector: SNResultsObserving {
    func request(_ request: SNRequest, didProduce result: SNResult) {
        guard let result = result as? SNClassificationResult,
              let top = result.classifications.first else { return }
        let detection = Detection(label: top.identifier, confidence: top.confidence)
        DispatchQueue.main.async { [weak self] in
            self?.onDetection?(detection)
        }
    }

    func request(_ request: SNRequest, didFailWithError error: Error) {
        DispatchQueue.main.async { [weak self] in
            self?.onError?(error)
        }
    }
}
