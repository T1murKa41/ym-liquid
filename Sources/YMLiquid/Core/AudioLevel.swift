import AVFoundation
import MediaToolbox

/// Thread-safe loudness meter fed by an audio tap; the UI polls `smoothed` every frame.
final class LevelMeter: @unchecked Sendable {
    static let shared = LevelMeter()
    private let lock = NSLock()
    private var raw: Float = 0
    private var smooth: Float = 0

    func push(_ value: Float) {
        lock.lock(); raw = value; lock.unlock()
    }

    /// 0…1, eased so it "breathes" instead of flickering.
    var smoothed: Float {
        lock.lock(); defer { lock.unlock() }
        // Slow attack and release so beats swell gently instead of flickering.
        let target = min(1, raw * 3)
        smooth += (target - smooth) * (target > smooth ? 0.06 : 0.03)
        return smooth
    }

    func reset() { lock.lock(); raw = 0; lock.unlock() }
}

enum AudioTap {
    /// Builds an audio mix whose tap reports RMS loudness to `LevelMeter.shared`.
    static func mix(for item: AVPlayerItem) async -> AVAudioMix? {
        guard let track = try? await item.asset.loadTracks(withMediaType: .audio).first else { return nil }

        var callbacks = MTAudioProcessingTapCallbacks(
            version: kMTAudioProcessingTapCallbacksVersion_0,
            clientInfo: nil,
            init: nil,
            finalize: nil,
            prepare: nil,
            unprepare: nil,
            process: { tap, frames, _, bufferList, framesOut, flagsOut in
                guard MTAudioProcessingTapGetSourceAudio(tap, frames, bufferList, flagsOut, nil, framesOut) == noErr else { return }
                var sum: Float = 0
                var count = 0
                for buffer in UnsafeMutableAudioBufferListPointer(bufferList) {
                    guard let p = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
                    let n = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
                    var i = 0
                    while i < n { sum += p[i] * p[i]; i += 4 }
                    count += n / 4
                }
                if count > 0 { LevelMeter.shared.push(sqrt(sum / Float(count))) }
            }
        )

        var tap: MTAudioProcessingTap?
        guard MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, &tap) == noErr,
              let tap else { return nil }

        let params = AVMutableAudioMixInputParameters(track: track)
        params.audioTapProcessor = tap
        let mix = AVMutableAudioMix()
        mix.inputParameters = [params]
        return mix
    }
}
