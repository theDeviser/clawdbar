// Records every scripted scene, in every ending, as an H.264 + AAC movie with
// its sound effects, from the app's own drawing code. Only the scene stage is
// recorded (440 × 30 pt, one sprite pixel = 2.5 pt, as on the bar), over black,
// with speech bubbles and captions, at 15 fps.
//   scene-videos/<id>-<ending>.mp4   (or <id>.mp4 for a scene with one ending)
// Built and run by `make scene-videos [SCENE=<id>] [ENDING="<name>"] [SCALE=4]`.
//   usage: record-scenes <out-dir> <sounds-dir> [scene-id|all] [pixel-scale] [ending]
// With an ending, only that one is recorded and the scene's other videos stay.
import AppKit
import AVFoundation

@main
struct RecordScenes {
    static let stage = NSSize(width: 440, height: 30)
    static let fps: Int32 = 15
    static let sampleRate = 44_100.0
    static let sceneVolume: Float = 0.45   // what the bar plays scene effects at (Sounds.swift)
    static let musicVolume: Float = 0.2    // the side project's default music volume (Config.swift)

    static func main() throws {
        let args = CommandLine.arguments
        guard args.count >= 3 else {
            warn("usage: record-scenes <out-dir> <sounds-dir> [scene-id|all] [pixel-scale]")
            exit(2)
        }
        let out = URL(fileURLWithPath: args[1], isDirectory: true)
        let sounds = URL(fileURLWithPath: args[2], isDirectory: true)
        let only = args.count > 3 && !args[3].isEmpty && args[3] != "all" ? args[3] : nil
        let scale = args.count > 4 ? max(1, Double(args[4]) ?? 4) : 4
        let onlyEnding = args.count > 5 && !args[5].isEmpty ? args[5] : nil
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

        if Palette.reduceMotion {
            warn("Reduce motion is on: scenes draw their still poster. Turn it off in System Settings → Accessibility → Display to record.")
            exit(1)
        }
        let entries = only.map { id in SceneCatalog.all.filter { $0.id == id } } ?? SceneCatalog.all
        guard !entries.isEmpty else {
            warn("no scene \"\(only ?? "")\" (scenes: \(SceneCatalog.all.map(\.id).joined(separator: ", ")))")
            exit(2)
        }

        var cache: [String: [Float]] = [:]
        var missing = Set<String>()
        for entry in entries {
            let type = entry.type
            var endings: [(Int?, String)] = type.endings.isEmpty
                ? [(nil, entry.id)]
                : type.endings.enumerated().map { ($0.offset, "\(entry.id)-\(slug($0.element))") }
            if let e = onlyEnding {
                endings = endings.filter { $0.0.map { type.endings[$0] == e } ?? false }
                guard !endings.isEmpty else { warn("\(entry.id) has no ending \"\(e)\" (\(type.endings.joined(separator: ", ")))"); exit(2) }
            }
            // Clear this scene's old recordings, so a renamed or removed ending doesn't linger.
            for f in (try? FileManager.default.contentsOfDirectory(atPath: out.path)) ?? []
            where onlyEnding == nil && (f == "\(entry.id).mp4" || (f.hasPrefix("\(entry.id)-") && f.hasSuffix(".mp4"))) {
                try? FileManager.default.removeItem(at: out.appendingPathComponent(f))
            }
            for (ending, name) in endings {
                let v = type.init(frame: NSRect(origin: .zero, size: stage))
                v.u = 2.5
                var ctx = SceneContext()   // a sample bar: 86% of the 5-hour limit, resetting in 2 h 14 min
                ctx.fivePercent = 86
                ctx.fiveResetsAt = Date().addingTimeInterval(2 * 3600 + 14 * 60)
                v.context = ctx
                v.seed = type.showcaseSeed
                v.forcedEnding = ending
                v.showsCaption = true
                v.restart()
                let length = v.playLength

                // Sound: every cue mixed at its tick, at the in-app scene volume.
                let total = Int(Double(length) / Double(fps) * sampleRate)
                var mix = [Float](repeating: 0, count: total)
                var cues: [String] = []
                for t in 0..<length {
                    guard let cue = v.sound(at: t) else { continue }
                    let file = cue.rawValue
                    if cache[file] == nil {
                        // Your own override in ~/.clawdbar/sounds wins, as in the app.
                        guard let s = Sounds.customURL(file).flatMap(load)
                                ?? load(sounds.appendingPathComponent("\(file).wav")) ?? load(sounds.appendingPathComponent("\(file).mp3")) else {
                            if missing.insert(file).inserted { warn("warning: no Resources/Sounds/\(file).wav or .mp3 — skipped") }
                            continue
                        }
                        cache[file] = s
                    }
                    let start = Int(Double(t) / Double(fps) * sampleRate)
                    for (i, s) in cache[file]!.enumerated() where start + i < total { mix[start + i] += s * sceneVolume }
                    cues.append("\(t):\(file)")
                }
                // The side project plays over "Numbers" at the default music
                // volume. The recorded "HUSS HUSS, HUSS!" carries its own bit of
                // the song, so the song steps aside for exactly the clip and
                // carries on from where it was, as in the app (Sounds.work).
                if entry.id == "side-project", let song = load(sounds.appendingPathComponent("numbers.mp3")) {
                    let huss = cues.compactMap { c -> Range<Int>? in
                        let p = c.split(separator: ":")
                        guard p.count == 2, p[1] == "huss", let t = Int(p[0]), let clip = cache["huss"] else { return nil }
                        let start = Int(Double(t) / Double(fps) * sampleRate)
                        return start..<(start + clip.count)
                    }
                    var at = 0
                    for i in 0..<total where !huss.contains(where: { $0.contains(i) }) {
                        mix[i] += song[at % song.count] * musicVolume
                        at += 1
                    }
                    cues.append("music:numbers")
                }
                let url = out.appendingPathComponent("\(name).mp4")
                try write(v, length: length, audio: mix, scale: scale, to: url)
                print("\(url.lastPathComponent)  \(length) ticks (\(String(format: "%.1f", Double(length) / Double(fps))) s), \(cues.count) sounds")
            }
        }
    }

    static func warn(_ s: String) { FileHandle.standardError.write((s + "\n").data(using: .utf8)!) }

    static func slug(_ s: String) -> String {
        let parts = s.lowercased().split { !($0.isLetter || $0.isNumber) || !$0.isASCII }
        return parts.joined(separator: "-")
    }

    /// A WAV or MP3 as mono float samples at 44.1 kHz (channels averaged, resampled if needed).
    static func load(_ url: URL) -> [Float]? {
        guard FileManager.default.fileExists(atPath: url.path),
              let file = try? AVAudioFile(forReading: url),
              let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buf)) != nil, let ch = buf.floatChannelData else { return nil }
        let n = Int(buf.frameLength), chans = Int(buf.format.channelCount)
        var mono = [Float](repeating: 0, count: n)
        for c in 0..<chans { for i in 0..<n { mono[i] += ch[c][i] / Float(chans) } }
        let rate = buf.format.sampleRate
        guard rate != sampleRate, rate > 0 else { return mono }
        let m = Int(Double(n) * sampleRate / rate)
        return (0..<m).map { j in
            let x = Double(j) * rate / sampleRate, i = Int(x), f = Float(x - Double(i))
            return i + 1 < n ? mono[i] * (1 - f) + mono[i + 1] * f : mono[min(i, n - 1)]
        }
    }

    static func write(_ v: SceneView, length: Int, audio: [Float], scale: Double, to url: URL) throws {
        try? FileManager.default.removeItem(at: url)
        let w = Int(stage.width * scale) / 2 * 2, h = Int(stage.height * scale) / 2 * 2
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)

        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: w, AVVideoHeightKey: h,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: max(2_000_000, w * h * 15 / 2),
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoMaxKeyFrameIntervalKey: 30,
            ],
        ])
        video.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h,
        ])
        let sound = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 128_000,
        ])
        sound.expectsMediaDataInRealTime = false
        writer.add(video)
        writer.add(sound)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)

        // Audio on its own queue, so the writer can interleave while frames are drawn here.
        let pcm = audio.map { Int16(max(-1, min(1, $0)) * 32767) }
        let done = DispatchGroup(); done.enter()
        var at = 0
        sound.requestMediaDataWhenReady(on: DispatchQueue(label: "audio")) {
            while sound.isReadyForMoreMediaData {
                if at >= pcm.count { sound.markAsFinished(); done.leave(); return }
                let n = min(4096, pcm.count - at)
                if let sb = sampleBuffer(pcm[at..<at + n], at: at) { sound.append(sb) }
                at += n
            }
        }

        let tr = NSAffineTransform(); tr.scale(by: CGFloat(Double(w) / stage.width))
        for t in 0..<length {
            while !video.isReadyForMoreMediaData { usleep(1000) }
            guard let pool = adaptor.pixelBufferPool else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
            var pb: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb)
            guard let px = pb else { throw CocoaError(.fileWriteUnknown) }
            CVPixelBufferLockBaseAddress(px, [])
            let cg = CGContext(data: CVPixelBufferGetBaseAddress(px), width: w, height: h, bitsPerComponent: 8,
                               bytesPerRow: CVPixelBufferGetBytesPerRow(px), space: CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: false)
            tr.concat()
            NSColor.black.setFill(); NSRect(origin: .zero, size: stage).fill()
            v.tick = t
            v.draw(v.bounds)
            NSGraphicsContext.restoreGraphicsState()
            CVPixelBufferUnlockBaseAddress(px, [])
            adaptor.append(px, withPresentationTime: CMTime(value: CMTimeValue(t), timescale: fps))
        }
        video.markAsFinished()
        done.wait()
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(length), timescale: fps))
        let finished = DispatchSemaphore(value: 0)
        writer.finishWriting { finished.signal() }
        finished.wait()
        if writer.status != .completed { throw writer.error ?? CocoaError(.fileWriteUnknown) }
    }

    /// Mono 16-bit PCM samples as a CMSampleBuffer starting at sample `at`.
    static func sampleBuffer(_ samples: ArraySlice<Int16>, at: Int) -> CMSampleBuffer? {
        var asbd = AudioStreamBasicDescription(mSampleRate: sampleRate, mFormatID: kAudioFormatLinearPCM,
                                               mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
                                               mBytesPerPacket: 2, mFramesPerPacket: 1, mBytesPerFrame: 2,
                                               mChannelsPerFrame: 1, mBitsPerChannel: 16, mReserved: 0)
        var fmt: CMAudioFormatDescription?
        guard CMAudioFormatDescriptionCreate(allocator: nil, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0,
                                             magicCookie: nil, extensions: nil, formatDescriptionOut: &fmt) == noErr else { return nil }
        let bytes = samples.count * 2
        var block: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: bytes, blockAllocator: nil,
                                                 customBlockSource: nil, offsetToData: 0, dataLength: bytes, flags: 0,
                                                 blockBufferOut: &block) == noErr, let bb = block else { return nil }
        _ = samples.withUnsafeBytes { CMBlockBufferReplaceDataBytes(with: $0.baseAddress!, blockBuffer: bb, offsetIntoDestination: 0, dataLength: bytes) }
        var sb: CMSampleBuffer?
        guard CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: nil, dataBuffer: bb, formatDescription: fmt!, sampleCount: samples.count,
            presentationTimeStamp: CMTime(value: CMTimeValue(at), timescale: CMTimeScale(sampleRate)),
            packetDescriptions: nil, sampleBufferOut: &sb) == noErr else { return nil }
        return sb
    }
}
