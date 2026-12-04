import CoreGraphics
import Foundation
import MSnipCore

/// 多页 PDF 的纸张、方向与图片版面：导出和预览共用这套计算
func testCollagePDFLayout() {
    let wide = CGSize(width: 1600, height: 900), tall = CGSize(width: 900, height: 1600)

    // 1) 纸张尺寸与方向：统一页宽没有固定纸张；自动按图片横竖选；手动方向优先
    check(CollagePDFPageLayout.paperSize(.uniformWidth, orientation: .auto, imageSize: wide) == nil, "统一页宽不使用固定纸张")
    let a4Auto = CollagePDFPageLayout.paperSize(.a4, orientation: .auto, imageSize: wide)
    check(a4Auto.map { $0.width > $0.height } == true, "横图自动用横版 A4")
    check(CollagePDFPageLayout.paperSize(.a4, orientation: .auto, imageSize: tall).map { $0.height > $0.width } == true, "竖图自动用竖版 A4")
    check(CollagePDFPageLayout.paperSize(.letter, orientation: .portrait, imageSize: wide) == CGSize(width: 612, height: 792), "手动竖版时横图也用竖版 Letter")
    check(CollagePDFPageLayout.paperSize(.letter, orientation: .landscape, imageSize: tall) == CGSize(width: 792, height: 612), "手动横版时竖图也用横版 Letter")

    // 2) 图片版面：大图等比缩进纸张可用区域并居中，四周至少留出边距，底部再留页码位置
    let page = CGSize(width: 595.28, height: 841.89)
    let big = CollagePDFPageLayout.imageRect(imageSize: CGSize(width: 800, height: 450), page: page, margin: 16, footer: 2)
    check(abs(big.width - (595.28 - 32)) < 0.01, "宽图按可用宽度缩放，左右各留 16 点边距，实际宽 \(big.width)")
    check(abs(big.height / big.width - 450.0 / 800.0) < 0.0001, "缩放保持图片比例")
    check(abs(big.midX - page.width / 2) < 0.01 && big.minY >= 18 - 0.01 && big.maxY <= page.height - 16 + 0.01, "图片水平居中，且不压住边距与页码位置")

    // 3) 小图不放大：保持传入的大小，居中
    let small = CollagePDFPageLayout.imageRect(imageSize: CGSize(width: 200, height: 120), page: page, margin: 16, footer: 0)
    check(small.size == CGSize(width: 200, height: 120) && abs(small.midX - page.width / 2) < 0.01, "小图保持原大小并居中，不会被拉大发糊")

    // 4) 选项兼容：旧配置没有纸张和方向时按统一页宽 / 自动
    var legacy = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(CollageOptions()))) as? [String: Any] ?? [:]
    legacy.removeValue(forKey: "pdfPaper"); legacy.removeValue(forKey: "pdfOrientation")
    let decoded = try? JSONDecoder().decode(CollageOptions.self, from: JSONSerialization.data(withJSONObject: legacy))
    check(decoded != nil && decoded?.pdfPaper == nil && decoded?.pdfOrientation == nil, "旧版配置能读取，纸张按统一页宽、方向自动")
    let saved = try? JSONDecoder().decode(CollageOptions.self, from: JSONEncoder().encode(CollageOptions(pdfPaper: .a4, pdfOrientation: .landscape)))
    check(saved?.pdfPaper == .a4 && saved?.pdfOrientation == .landscape, "纸张与方向会随配置保存")

    // 5) 实际导出：横图一页、竖图一页，读回 PDF 检查每页确实是对应方向的 A4
    func solid(_ w: Int, _ h: Int) -> CGImage {
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(srgbRed: 0.3, green: 0.5, blue: 0.7, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()!
    }
    let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("msnip-a4-\(UUID().uuidString).pdf")
    defer { try? FileManager.default.removeItem(at: url) }
    let ok = ImageCollageStitcher.exportMultiPagePDF(images: [solid(1600, 900), solid(900, 1600)], padPx: 32, paper: .a4, orientation: .auto, to: url)
    let doc = CGPDFDocument(url as CFURL)
    let boxes = (1...max(1, doc?.numberOfPages ?? 0)).compactMap { doc?.page(at: $0)?.getBoxRect(.mediaBox) }
    check(ok && doc?.numberOfPages == 2, "导出两页 PDF")
    check(boxes.count == 2 && abs(boxes[0].width - 841.89) < 0.5 && abs(boxes[0].height - 595.28) < 0.5, "横图那页是横版 A4，实际 \(boxes.first.map { "\($0.size)" } ?? "无")")
    check(boxes.count == 2 && abs(boxes[1].width - 595.28) < 0.5 && abs(boxes[1].height - 841.89) < 0.5, "竖图那页是竖版 A4")

    // 读回与实测相同的两张小截图，直接断言 PDF 的纸张尺寸（点），包括旧配置的原始整数值。
    let screenshots = [solid(264, 54), solid(534, 278)]
    func sheetSizes(_ paper: CollagePDFPaper, pad: Int = 0, numbers: CollagePDFPageNumberStyle = .none) -> [CGSize] {
        guard ImageCollageStitcher.exportMultiPagePDF(images: screenshots, padPx: pad, pageNumber: numbers, paper: paper, to: url),
              let doc = CGPDFDocument(url as CFURL), doc.numberOfPages == 2 else { return [] }
        return [1, 2].compactMap { doc.page(at: $0)?.getBoxRect(.mediaBox).size }
    }
    guard let perImage = CollagePDFPaper(rawValue: 3) else { check(false, "缺少按每张原图大小分页的选项"); return }
    check(sheetSizes(perImage) == [CGSize(width: 264, height: 54), CGSize(width: 534, height: 278)], "无边距、无页码时，原图每个像素占一个 PDF 点")
    check(sheetSizes(perImage, pad: 20, numbers: .fraction) == [CGSize(width: 284, height: 82), CGSize(width: 554, height: 306)],
          "边距与页码空间加在原图外面，不挤压图片")
    let oldMode = try? JSONDecoder().decode(CollagePDFPaper.self, from: Data("0".utf8))
    check(oldMode.map { sheetSizes($0) } == [CGSize(width: 595, height: 122), CGSize(width: 595, height: 310)],
          "旧版已保存的纸张 0 必须保持原有统一页宽与取整方式")
}
