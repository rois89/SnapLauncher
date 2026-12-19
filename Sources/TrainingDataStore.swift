//
//  TrainingDataStore.swift
//  SnapLauncher
//
//  Stage 2: manages the on-disk folders of labeled training clips that the
//  later Create ML stage (stage 3) will train a sound classifier on. One
//  folder per class, one .wav file per clip. This is exactly the layout
//  Create ML's sound classifier builder expects: a parent folder containing
//  one subfolder per label, each full of audio files for that label.
//

import Foundation

enum TrainingClass: String, CaseIterable {
    case snap = "Snap"
    case speech = "Speech"
    case ambient = "Ambient"

    var instructionText: String {
        switch self {
        case .snap:
            return "Record 8 to 10 individual snaps. Alternate your left and right hand. Each take below records one single snap, stop a little after the snap sound."
        case .speech:
            return "Record about 15 seconds of normal talking or conversation, the way you'd actually speak day to day."
        case .ambient:
            return "Record about 15 seconds of your room's actual background noise (traffic, fan, etc.), without talking or snapping."
        }
    }
}

final class TrainingDataStore {

    static let shared = TrainingDataStore()

    let rootURL: URL

    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        rootURL = appSupport.appendingPathComponent("SnapLauncher/TrainingData", isDirectory: true)
        for trainingClass in TrainingClass.allCases {
            try? FileManager.default.createDirectory(at: folderURL(for: trainingClass), withIntermediateDirectories: true)
        }
    }

    func folderURL(for trainingClass: TrainingClass) -> URL {
        rootURL.appendingPathComponent(trainingClass.rawValue, isDirectory: true)
    }

    func clipURLs(for trainingClass: TrainingClass) -> [URL] {
        let folder = folderURL(for: trainingClass)
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.contentModificationDateKey]
        )) ?? []
        return files
            .filter { $0.pathExtension.lowercased() == "wav" }
            .sorted { lhs, rhs in
                let lDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                let rDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                return lDate < rDate
            }
    }

    func count(for trainingClass: TrainingClass) -> Int {
        clipURLs(for: trainingClass).count
    }

    func nextClipURL(for trainingClass: TrainingClass) -> URL {
        let timestamp = Int(Date().timeIntervalSince1970 * 1000)
        return folderURL(for: trainingClass).appendingPathComponent("\(trainingClass.rawValue.lowercased())_\(timestamp).wav")
    }

    func delete(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    func deleteAll(for trainingClass: TrainingClass) {
        for url in clipURLs(for: trainingClass) {
            delete(url)
        }
    }
}
