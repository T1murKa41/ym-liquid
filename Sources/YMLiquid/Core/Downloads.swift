import Foundation
import SwiftUI

/// Saves tracks as mp3 files in Application Support so they play without internet.
@MainActor
@Observable
final class DownloadManager {
    enum State: Equatable { case queued, downloading, done, failed }

    private(set) var tracks: [Track] = []          // downloaded, newest first
    private(set) var states: [String: State] = [:]
    private(set) var totalBytes: Int64 = 0

    @ObservationIgnored var api: YandexMusicAPI?
    @ObservationIgnored var highQuality: () -> Bool = { true }
    @ObservationIgnored private var pending: [Track] = []
    @ObservationIgnored private var running = 0
    private let maxConcurrent = 3

    let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("YMLiquid/Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()
    private var indexURL: URL { folder.appendingPathComponent("index.json") }

    init() {
        if let data = try? Data(contentsOf: indexURL),
           let saved = try? JSONDecoder().decode([Track].self, from: data) {
            tracks = saved.filter { FileManager.default.fileExists(atPath: fileURL(for: $0.id).path) }
            for t in tracks { states[t.id] = .done }
        }
        recomputeSize()
    }

    // MARK: Queries

    func fileURL(for trackID: String) -> URL { folder.appendingPathComponent("\(trackID).mp3") }

    func localURL(for trackID: String) -> URL? {
        states[trackID] == .done ? fileURL(for: trackID) : nil
    }

    func state(of track: Track) -> State? { states[track.id] }
    func isDownloaded(_ track: Track) -> Bool { states[track.id] == .done }
    func allDownloaded(_ list: [Track]) -> Bool {
        let playable = list.filter(\.available)
        return !playable.isEmpty && playable.allSatisfy(isDownloaded)
    }
    var activeCount: Int { states.values.filter { $0 == .queued || $0 == .downloading }.count }

    // MARK: Actions

    func download(_ list: [Track]) {
        for t in list where t.available && states[t.id] != .done && states[t.id] != .downloading && states[t.id] != .queued {
            states[t.id] = .queued
            pending.append(t)
        }
        pump()
    }

    func remove(_ track: Track) {
        try? FileManager.default.removeItem(at: fileURL(for: track.id))
        tracks.removeAll { $0 == track }
        states[track.id] = nil
        save()
    }

    func remove(_ list: [Track]) { list.forEach(remove) }

    func removeAll() {
        pending.removeAll()
        for t in tracks { try? FileManager.default.removeItem(at: fileURL(for: t.id)) }
        tracks = []
        states = states.filter { $0.value == .downloading }
        save()
    }

    // MARK: Internals

    private func pump() {
        while running < maxConcurrent, !pending.isEmpty {
            let track = pending.removeFirst()
            guard states[track.id] == .queued else { continue }
            running += 1
            states[track.id] = .downloading
            Task {
                await fetch(track)
                running -= 1
                pump()
            }
        }
    }

    private func fetch(_ track: Track) async {
        guard let api else { states[track.id] = .failed; return }
        do {
            let remote = try await api.streamURL(trackID: track.id, highQuality: highQuality())
            let tmp = try await api.download(remote)
            let dest = fileURL(for: track.id)
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.moveItem(at: tmp, to: dest)
            guard states[track.id] == .downloading else { try? FileManager.default.removeItem(at: dest); return }
            states[track.id] = .done
            tracks.removeAll { $0 == track }
            tracks.insert(track, at: 0)
            save()
        } catch {
            states[track.id] = .failed
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(tracks) { try? data.write(to: indexURL, options: .atomic) }
        recomputeSize()
    }

    private func recomputeSize() {
        totalBytes = tracks.reduce(0) { sum, t in
            let size = (try? FileManager.default.attributesOfItem(atPath: fileURL(for: t.id).path)[.size] as? Int64) ?? 0
            return sum + (size ?? 0)
        }
    }
}
