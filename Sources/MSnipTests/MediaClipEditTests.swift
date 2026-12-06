import AVFoundation
import CoreGraphics
import CoreMedia
import Foundation
import MSnipCore

private func makeSolidFrame(width: Int, height: Int, r: CGFloat, g: CGFloat, b: CGFloat) -> CGImage {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.setFillColor(CGColor(srgbRed: r, green: g, blue: b, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    // 画一条随颜色偏移的亮条，确保画面含真实变化且可验证帧提取
    ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
    ctx.fill(CGRect(x: Int(r * CGFloat(width - 24)), y: 12, width: 20, height: height - 24))
    return ctx.makeImage()!
}

private func makeSilentAudioSample(numSamples: Int = 1024, sampleRate: Double = 48_000) -> CMSampleBuffer? {
    var asbd = AudioStreamBasicDescription(
        mSampleRate: sampleRate,
        mFormatID: kAudioFormatLinearPCM,
        mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
        mBytesPerPacket: 8,
        mFramesPerPacket: 1,
        mBytesPerFrame: 8,
        mChannelsPerFrame: 2,
        mBitsPerChannel: 32,
        mReserved: 0
    )
    var formatDesc: CMAudioFormatDescription?
    guard CMAudioFormatDescriptionCreate(
        allocator: kCFAllocatorDefault, asbd: &asbd, layoutSize: 0, layout: nil,
        magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &formatDesc
    ) == noErr, let desc = formatDesc else { return nil }

    let byteCount = numSamples * 8
    var blockBuf: CMBlockBuffer?
    guard CMBlockBufferCreateWithMemoryBlock(
        allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: byteCount,
        blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0,
        dataLength: byteCount, flags: 0, blockBufferOut: &blockBuf
    ) == noErr, let block = blockBuf else { return nil }
    _ = CMBlockBufferFillDataBytes(with: 0, blockBuffer: block, offsetIntoDestination: 0, dataLength: byteCount)

    var timing = CMSampleTimingInfo(
        duration: CMTime(value: 1, timescale: CMTimeScale(sampleRate)),
        presentationTimeStamp: .zero,
        decodeTimeStamp: .invalid
    )
    var sampleBuf: CMSampleBuffer?
    guard CMSampleBufferCreateReady(
        allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: desc,
        sampleCount: numSamples, sampleTimingEntryCount: 1, sampleTimingArray: &timing,
        sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sampleBuf
    ) == noErr else { return nil }
    return sampleBuf
}

func testMediaClipEditingAndConversion() {
    // 1) MediaClipEditPlan：磁吸单轨片段模型（分割、删除自动磁吸、无损边缘拉伸、倍速、比例裁剪）
    var plan = MediaClipEditPlan(totalDuration: 10.0, sourceFormat: .mp4)
    check(plan.isIdentityExport, "初始方案应为无损原样直出")
    check(plan.isLosslessPassthroughEligible, "未改倍速/未静音/无多段切分的 MP4 应可走 Passthrough")
    check(abs(plan.outputDuration - 10.0) < 0.001, "初始导出时长应等于 10s")
    check(plan.clips.count == 1, "初始应为 1 个完整片段")

    plan.setOuterTrim(start: 1.0, end: 9.0)
    check(!plan.isIdentityExport && plan.isLosslessPassthroughEligible, "仅首尾裁切时仍应允许无损 Passthrough")
    check(abs(plan.outputDuration - 8.0) < 0.001, "1s→9s 首尾裁切后时长应为 8s")

    // 在磁吸时间轴 3.0s（源 4.0s）与 5.0s（源 6.0s）处分割两次 → 3 段 [1,4] [4,6] [6,9]
    let split1 = plan.split(atTimelineSeconds: 3.0)
    check(split1 == 1 && plan.clips.count == 2, "首次分割应切为 2 段并返回右段索引 1")
    let split2 = plan.split(atTimelineSeconds: 5.0)
    check(split2 == 2 && plan.clips.count == 3, "二次分割应切为 3 段并返回右段索引 2")

    // 删除中间片段 [4,6] → 磁吸拼紧为 [1,4] 与 [6,9]，源保留 6.0s
    let afterDel = plan.deleteClip(at: 1)
    check(afterDel == 1 && plan.clips.count == 2, "删除中间片段后应剩 2 段并自动选中右侧接续块")
    check(!plan.isLosslessPassthroughEligible, "多段磁吸拼接必须走重编码而非 Passthrough")
    let kept = plan.keptSegments()
    check(kept.count == 2 && abs(kept[0].start - 1.0) < 0.01 && abs(kept[0].end - 4.0) < 0.01 && abs(kept[1].start - 6.0) < 0.01 && abs(kept[1].end - 9.0) < 0.01,
          "删去中间段后应磁吸剩下 [1,4] 与 [6,9]，实际: \(kept)")
    check(abs(plan.sourceKeptDuration - 6.0) < 0.01, "源保留时长应为 6.0s")

    // 磁吸时间轴 ↔ 源时间双向映射 + 跨片段连播跳转
    let posInClip1 = plan.sourcePosition(forTimelineSeconds: 3.5)
    check(posInClip1.clipIndex == 1 && abs(posInClip1.sourceTime - 6.5) < 0.01, "时间轴 3.5s 应映射到第 2 段源 6.5s，实际: \(posInClip1)")
    let backToTL = plan.timelineSeconds(forSourceTime: 6.5, preferredClipIndex: 1)
    check(backToTL != nil && abs(backToTL! - 3.5) < 0.01, "源 6.5s 应映射回磁吸时间轴 3.5s，实际: \(String(describing: backToTL))")
    let crossNext = plan.nextPlayableSourcePosition(from: 4.05, currentClipIndex: 0)
    check(crossNext != nil && crossNext!.clipIndex == 1 && abs(crossNext!.sourceTime - 6.0) < 0.01,
          "第 1 段播至终点后应无缝跳至第 2 段 6.0s，实际: \(String(describing: crossNext))")
    check(plan.nextPlayableSourcePosition(from: 9.05, currentClipIndex: 1) == nil, "播至末段终点应返回 nil")

    // 无损边缘拉伸：将第 1 段右缘拉回至 4.5s（恢复被删掉的一部分），再收窄回 3.5s
    check(plan.trimClipEdge(at: 0, isStart: false, toSourceTime: 4.5), "无损右拉第 1 段应成功恢复 0.5s")
    check(abs(plan.clips[0].end - 4.5) < 0.01 && abs(plan.sourceKeptDuration - 6.5) < 0.01, "拉回后源保留时长应为 6.5s")
    check(plan.trimClipEdge(at: 0, isStart: false, toSourceTime: 7.0), "右拉超过下一段起点时应自动贴齐至 6.0s 不越界")
    check(abs(plan.clips[0].end - 6.0) < 0.01, "夹紧后第 1 段终点不应超过下一段起点 6.0s")
    check(plan.trimClipEdge(at: 0, isStart: false, toSourceTime: 4.0), "收回到 4.0s 应成功")

    // 不可删除最后 1 段
    var singlePlan = MediaClipEditPlan(totalDuration: 4.0, sourceFormat: .mp4)
    check(singlePlan.deleteClip(at: 0) == nil && singlePlan.clips.count == 1, "只剩 1 个片段时不可删除")

    // 倍速折算
    plan.speed = .double
    check(abs(plan.outputDuration - 3.0) < 0.01, "6.0s 保留片段在 2× 倍速下导出时长应为 3.0s")
    plan.speed = .half
    check(abs(plan.outputDuration - 12.0) < 0.01, "6.0s 保留片段在 0.5× 慢放时导出时长应为 12.0s")

    // 1b) MediaClipEditHistory：60 步 CoW 全局撤销 / 重做 / 拖拽事务合并 / 重置可撤回
    var history = MediaClipEditHistory(initial: MediaClipEditPlan(totalDuration: 10.0, sourceFormat: .mp4))
    check(!history.canUndo && !history.canRedo && !history.hasEdits, "初始历史应无撤销/重做且未改动")
    check(history.commit { p in p.split(atTimelineSeconds: 4.0) != nil }, "提交分割应压栈")
    check(history.canUndo && history.current.clips.count == 2 && history.hasEdits, "分割后应可撤销")
    history.beginTransaction()
    history.updateWithoutHistory { p in _ = p.trimClipEdge(at: 0, isStart: true, toSourceTime: 0.8) }
    history.updateWithoutHistory { p in _ = p.trimClipEdge(at: 0, isStart: true, toSourceTime: 1.5) }
    history.commitTransaction()
    check(abs(history.current.clips[0].start - 1.5) < 0.01, "拖拽事务终点应生效")
    check(history.undo() && abs(history.current.clips[0].start - 0.0) < 0.01 && history.current.clips.count == 2,
          "撤销 1 次应整笔回退整个拖拽事务，保留之前的分割")
    check(history.redo() && abs(history.current.clips[0].start - 1.5) < 0.01, "重做应恢复拖拽后的 1.5s 入点")
    check(history.resetAll() && !history.hasEdits && history.current.clips.count == 1, "重置应恢复原始单段状态")
    check(history.canUndo && history.undo() && history.current.clips.count == 2, "重置本身也应可按 ⌘Z 撤回")

    // 1c) 画面比例预设与归一化裁切像素对齐
    let squareCrop = CropAspectPreset.ratio1x1.centeredNormalizedRect(for: CGSize(width: 160, height: 120))
    check(squareCrop != nil && abs(squareCrop!.width - 0.75) < 0.001 && abs(squareCrop!.height - 1.0) < 0.001,
          "160×120 画面切 1:1 应居中取宽 0.75×高 1.0，实际: \(String(describing: squareCrop))")
    plan.normalizedCropRect = CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)
    check(plan.hasCrop && !plan.isLosslessPassthroughEligible, "存在画面裁切时必须禁用 Passthrough 并走画面重编码")
    let pxCrop = plan.pixelCropRect(for: CGSize(width: 160, height: 120), evenAligned: true)
    check(pxCrop == CGRect(x: 40, y: 30, width: 80, height: 60), "中心 50% 画面裁切像素坐标应为 (40,30,80,60)，实际 \(pxCrop)")

    // 2) GIF 帧调度：首尾裁切 + 分割删除中间段 + 2× 加速
    var gifPlan = MediaClipEditPlan(totalDuration: 2.0, sourceFormat: .gif)
    gifPlan.setOuterTrim(start: 0.2, end: 1.8)
    _ = gifPlan.split(atTimelineSeconds: 0.6) // 源 0.8s
    _ = gifPlan.split(atTimelineSeconds: 1.0) // 源 1.2s
    _ = gifPlan.deleteClip(at: 1)             // 删去 [0.8, 1.2]，剩下 [0.2,0.8] + [1.2,1.8] = 1.2s
    gifPlan.speed = .double // 导出 0.6s
    let starts = (0..<20).map { Double($0) * 0.1 }
    let delays = Array(repeating: 0.1, count: 20)
    let framePlans = gifPlan.planGIFFrames(frameStartTimes: starts, frameDelays: delays)
    check(framePlans.count == 12, "20 帧 GIF 裁去头尾 0.4s 与中间 0.4s 后应保留 12 帧，实际 \(framePlans.count)")
    let gifOutDur = framePlans.reduce(0.0) { $0 + $1.delay }
    check(abs(gifOutDur - 0.6) < 0.05, "2× 倍速导出 GIF 总时长应接近 0.6s，实际 \(gifOutDur)")
    check(!framePlans.contains(where: { $0.sourceIndex == 9 || $0.sourceIndex == 10 }), "已删片段内的源帧不应出现在导出帧列表中")

    // 3) RecordingOptions 新增 captureMicrophone 的向后兼容反序列化
    let legacyJSON = #"{"gifFPS":15,"gifMaxLongSide":1280,"mp4FPS":60,"mp4Resolution":"high","showsCursor":true,"captureSystemAudio":true}"#.data(using: .utf8)!
    let decodedLegacy = try? JSONDecoder().decode(RecordingOptions.self, from: legacyJSON)
    check(decodedLegacy != nil && decodedLegacy!.captureSystemAudio && !decodedLegacy!.captureMicrophone,
          "旧配置 JSON 缺少 captureMicrophone 字段时必须默认解码为 false")
    var withMic = RecordingOptions(captureSystemAudio: true, captureMicrophone: true)
    withMic.captureMicrophone = true
    let rtData = try? JSONEncoder().encode(withMic)
    let rtDecoded = rtData.flatMap { try? JSONDecoder().decode(RecordingOptions.self, from: $0) }
    check(rtDecoded == withMic && rtDecoded?.captureMicrophone == true, "captureMicrophone 编码/解码往返应保持一致")

    // 4) 端到端真实媒体导出：MP4 剪辑/中删/倍速/静音 + MP4→GIF + GIF 剪辑/倍速 + 静帧抓取
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("MSnipEditTests-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }

    let sema = DispatchSemaphore(value: 0)
    var asyncErrors: [String] = []
    Task {
        // 4a) 构造真实 2.4s 带音频 MP4 与 1.6s GIF
        let srcMP4 = dir.appendingPathComponent("src.mp4")
        let mp4Enc = MediaClipEncoder(
            format: .mp4,
            outputURL: srcMP4,
            options: RecordingOptions(mp4Resolution: .native, captureSystemAudio: true),
            targetMP4FPS: 30
        )
        for i in 0..<24 {
            let t = Double(i) * 0.1
            let frac = CGFloat(i) / 24.0
            mp4Enc.appendFrame(makeSolidFrame(width: 160, height: 120, r: frac, g: 0.35, b: 1.0 - frac), at: t)
            if let audio = makeSilentAudioSample(numSamples: 4800) {
                mp4Enc.appendAudioSampleBuffer(audio, at: t)
            }
            try? await Task.sleep(nanoseconds: 12_000_000)
        }
        guard let readyMP4 = await mp4Enc.finish(finalTimestamp: 2.4) else {
            asyncErrors.append("生成测试源 MP4 失败")
            sema.signal()
            return
        }
        let srcMP4Dur = (try? await AVURLAsset(url: readyMP4).load(.duration)).map(CMTimeGetSeconds) ?? 0
        if srcMP4Dur < 2.0 {
            asyncErrors.append("测试源 MP4 时长不足: \(srcMP4Dur)s (written=\(mp4Enc.mp4FrameStatistics.written), bp=\(mp4Enc.mp4FrameStatistics.backpressureDrops))")
        }

        let hasAudioBefore = await MediaClipExporter.hasAudioTrack(url: readyMP4)
        if !hasAudioBefore { asyncErrors.append("测试源 MP4 应包含音频轨") }

        // 4b) MP4 首尾裁切 + 中删 + 画面空间裁切 + 2× 倍速 + 一键静音
        let editedMP4URL = dir.appendingPathComponent("edited.mp4")
        var mp4Plan = MediaClipEditPlan(
            totalDuration: 2.4,
            sourceFormat: .mp4,
            speed: .double,
            muteAudio: true,
            normalizedCropRect: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)
        )
        mp4Plan.setOuterTrim(start: 0.2, end: 2.2)
        _ = mp4Plan.split(atTimelineSeconds: 0.7) // 源 0.9s
        _ = mp4Plan.split(atTimelineSeconds: 1.3) // 源 1.5s
        _ = mp4Plan.deleteClip(at: 1)             // 保留 1.4s → 2× 后约 0.7s
        if let outMP4 = await MediaClipExporter.export(sourceURL: readyMP4, plan: mp4Plan, outputURL: editedMP4URL) {
            let outAsset = AVURLAsset(url: outMP4)
            let outDur = (try? await outAsset.load(.duration)).map(CMTimeGetSeconds) ?? 0
            let hasAudioAfter = await MediaClipExporter.hasAudioTrack(url: outMP4)
            let outSize = await MediaClipExporter.videoPixelSize(url: outMP4) ?? .zero
            if hasAudioAfter { asyncErrors.append("开启一键静音后导出 MP4 不应包含音轨") }
            if outDur < 0.45 || outDur > 1.05 { asyncErrors.append("MP4 中删+2× 倍速后时长异常: \(outDur)s") }
            if Int(outSize.width) != 80 || Int(outSize.height) != 60 { asyncErrors.append("MP4 画面空间裁切输出尺寸应为 80×60，实际: \(outSize)") }
        } else {
            asyncErrors.append("MP4 剪辑+中删+画面裁切+倍速+静音导出失败")
        }

        // 4d) MP4 当前帧静图抽取（验证同步应用画面裁切）
        if let snapCropped = await MediaClipExporter.extractFrame(
            from: readyMP4, format: .mp4, at: 1.0,
            normalizedCropRect: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)
        ) {
            if snapCropped.width != 80 || snapCropped.height != 60 {
                asyncErrors.append("MP4 裁切抽帧尺寸应为 80×60，实际: \(snapCropped.width)×\(snapCropped.height)")
            }
        } else {
            asyncErrors.append("MP4 裁切抽帧返回 nil")
        }

        // 4c) MP4 → GIF 互转
        let convertedGIFURL = dir.appendingPathComponent("converted.gif")
        var toGIFPlan = MediaClipEditPlan(totalDuration: 2.4, sourceFormat: .mp4, outputFormat: .gif, speed: .fast15)
        toGIFPlan.setOuterTrim(start: 0.2, end: 2.0)
        if let outGIF = await MediaClipExporter.export(sourceURL: readyMP4, plan: toGIFPlan, outputURL: convertedGIFURL, gifMaxLongSide: 320, gifFPS: 10),
           let track = MediaClipExporter.loadGIFTrack(from: outGIF) {
            if track.frameCount < 4 { asyncErrors.append("MP4 转 GIF 帧数过少: \(track.frameCount)") }
            if track.pixelSize.width < 100 || track.pixelSize.height < 80 { asyncErrors.append("MP4 转 GIF 尺寸异常: \(track.pixelSize)") }
        } else {
            asyncErrors.append("MP4 → GIF 导出或解析失败")
        }

        // 4d) MP4 当前帧静图抽取
        if let snapMP4 = await MediaClipExporter.extractFrame(from: readyMP4, format: .mp4, at: 1.0) {
            if snapMP4.width != 160 || snapMP4.height != 120 { asyncErrors.append("MP4 抽帧尺寸不匹配: \(snapMP4.width)×\(snapMP4.height)") }
        } else {
            asyncErrors.append("MP4 抽帧返回 nil")
        }

        // 4e) 真实 GIF 剪辑 + 中删 + 2× 倍速 + 抽帧
        let srcGIF = dir.appendingPathComponent("src.gif")
        let gifEnc = MediaClipEncoder(format: .gif, outputURL: srcGIF, options: RecordingOptions(gifFPS: 10, gifMaxLongSide: 480))
        for i in 0..<16 {
            let frac = CGFloat(i) / 16.0
            gifEnc.appendFrame(makeSolidFrame(width: 140, height: 100, r: frac, g: 0.6, b: 0.4), at: Double(i) * 0.1)
        }
        if let readyGIF = await gifEnc.finish(finalTimestamp: 1.6),
           let srcTrack = MediaClipExporter.loadGIFTrack(from: readyGIF) {
            var editGIFPlan = MediaClipEditPlan(totalDuration: srcTrack.totalDuration, sourceFormat: .gif, speed: .double)
            editGIFPlan.setOuterTrim(start: 0.2, end: srcTrack.totalDuration - 0.2)
            _ = editGIFPlan.split(atTimelineSeconds: 0.4)
            _ = editGIFPlan.split(atTimelineSeconds: 0.75)
            _ = editGIFPlan.deleteClip(at: 1)
            let editedGIFURL = dir.appendingPathComponent("edited.gif")
            if let outGIF = await MediaClipExporter.export(sourceURL: readyGIF, plan: editGIFPlan, outputURL: editedGIFURL),
               let outTrack = MediaClipExporter.loadGIFTrack(from: outGIF) {
                if outTrack.frameCount >= srcTrack.frameCount {
                    asyncErrors.append("GIF 裁切中删后帧数应减少: src=\(srcTrack.frameCount), out=\(outTrack.frameCount)")
                }
                if outTrack.totalDuration >= srcTrack.totalDuration * 0.7 {
                    asyncErrors.append("GIF 2× 倍速后时长应明显缩短: src=\(srcTrack.totalDuration), out=\(outTrack.totalDuration)")
                }
            } else {
                asyncErrors.append("GIF 剪辑导出失败")
            }

            if let snapGIF = await MediaClipExporter.extractFrame(from: readyGIF, format: .gif, at: 0.5) {
                if snapGIF.width != 140 || snapGIF.height != 100 {
                    asyncErrors.append("GIF 抽帧尺寸不匹配: \(snapGIF.width)×\(snapGIF.height)")
                }
            } else {
                asyncErrors.append("GIF 抽帧返回 nil")
            }
        } else {
            asyncErrors.append("生成测试源 GIF 失败")
        }

        sema.signal()
    }
    check(sema.wait(timeout: .now() + 20) == .success, "端到端媒体剪辑与转码测试应在 20 秒内完成")
    check(asyncErrors.isEmpty, "媒体剪辑与转码失败: \(asyncErrors.joined(separator: "; "))")
}
