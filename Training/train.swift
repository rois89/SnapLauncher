//
//  train.swift
//  SnapLauncher - Stage 3 training tool
//
//  Standalone command-line tool, separate from the menu bar app itself.
//  Trains a Create ML sound classifier from the labeled clips recorded in
//  stage 2 (~/Library/Application Support/SnapLauncher/TrainingData, with
//  Snap/, Speech/, Ambient/ subfolders), then exports a .mlmodel file.
//
//  Run manually whenever you want to (re)train after recording more clips:
//      bash train.sh
//
//  Stage 4 update: the model now saves into the same Application Support
//  folder the rest of the app uses, so the live detector (SnapDetector in
//  the main app) can always find it at a fixed, predictable path instead
//  of depending on wherever this project folder happens to live.
//
//  API verified against current Apple docs (not from memory):
//  MLSoundClassifier.DataSource.labeledDirectories(at:) builds a data
//  source straight from our Snap/Speech/Ambient folder layout.
//  MLSoundClassifier(trainingData:) trains synchronously. classifier.write
//  (to:metadata:) exports the .mlmodel, creating intermediate directories
//  as needed. trainingMetrics / validationMetrics expose classificationError
//  (fraction wrong; accuracy = 1 - that).
//

import Foundation
import CreateML

let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
let trainingDataURL = appSupport.appendingPathComponent("SnapLauncher/TrainingData", isDirectory: true)
let modelOutputURL = appSupport.appendingPathComponent("SnapLauncher/SnapClassifier.mlmodel")

print("Training data folder: \(trainingDataURL.path)")
print("Output model will be saved to: \(modelOutputURL.path)")
print("")

guard FileManager.default.fileExists(atPath: trainingDataURL.path) else {
    print("ERROR: training data folder not found. Run stage 2 (Voice & Snap Training) first.")
    exit(1)
}

for sub in ["Snap", "Speech", "Ambient"] {
    let folder = trainingDataURL.appendingPathComponent(sub)
    let count = (try? FileManager.default.contentsOfDirectory(atPath: folder.path).count) ?? 0
    print("\(sub): \(count) file(s)")
}
print("")

let dataSource = MLSoundClassifier.DataSource.labeledDirectories(at: trainingDataURL)

print("Starting training... this can take anywhere from under a minute to a few minutes.")
print("")

do {
    let classifier = try MLSoundClassifier(trainingData: dataSource)

    print("== Training finished ==")

    let trainingAccuracy = 1.0 - classifier.trainingMetrics.classificationError
    print(String(format: "Training accuracy: %.1f%%", trainingAccuracy * 100))

    let validationAccuracy = 1.0 - classifier.validationMetrics.classificationError
    print(String(format: "Validation accuracy: %.1f%% (unreliable with this little data, ignore if it looks odd)", validationAccuracy * 100))

    let metadata = MLModelMetadata(
        author: "SnapLauncher",
        shortDescription: "Classifies snap / speech / ambient sounds for SnapLauncher.",
        version: "1.0"
    )
    try classifier.write(to: modelOutputURL, metadata: metadata)
    print("")
    print("Saved model to: \(modelOutputURL.path)")
} catch {
    print("Training failed with error:")
    print(error)
    exit(1)
}
