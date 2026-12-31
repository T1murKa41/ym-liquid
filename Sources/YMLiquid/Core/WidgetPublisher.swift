import AppKit
import WidgetKit

@MainActor
final class WidgetPublisher {
    private var currentID: String?
    private var artwork: Data?
    private var lastSnapshot: WidgetSnapshot?
    private var pending: Task<Void, Never>?

    func update(track: Track?, playing: Bool, image: NSImage? = nil, immediately: Bool = false) {
        guard let file = WidgetSnapshot.file else { return }
        pending?.cancel()
        if currentID != track?.id {
            currentID = track?.id
            artwork = nil
        }
        guard let track else {
            lastSnapshot = nil
            try? FileManager.default.removeItem(at: file)
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
            return
        }
        if let image { artwork = thumbnail(image) }
        let snapshot = WidgetSnapshot(title: track.displayTitle, artist: track.artistNames,
                                      playing: playing, artwork: artwork)
        guard snapshot != lastSnapshot else { return }
        if immediately {
            publish(snapshot, to: file)
        } else {
            pending = Task {
                // Coalesce player status changes and the artwork callback.
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else { return }
                publish(snapshot, to: file)
            }
        }
    }

    private func publish(_ snapshot: WidgetSnapshot, to file: URL) {
        do {
            try JSONEncoder().encode(snapshot).write(to: file, options: .atomic)
            lastSnapshot = snapshot
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
        } catch {
            NSLog("YM Liquid widget: %@", error.localizedDescription)
        }
    }

    private func thumbnail(_ image: NSImage) -> Data? {
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 240, pixelsHigh: 240,
                                            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                            isPlanar: false, colorSpaceName: .deviceRGB,
                                            bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        image.draw(in: NSRect(x: 0, y: 0, width: 240, height: 240))
        return bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.8])
    }
}
