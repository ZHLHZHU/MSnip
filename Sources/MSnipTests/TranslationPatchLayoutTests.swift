import CoreGraphics
import Foundation
import MSnipCore

/// 原位翻译底色块：译文放不下时向右、再向下扩进空白处，不压住其他段落和内容
func testTranslationPatchLayout() {
    let bounds = CGRect(x: 0, y: 0, width: 600, height: 300)
    let source = CGRect(x: 20, y: 20, width: 100, height: 60)
    // 假定译文总面积 9000：宽度为 w 时需要 9000 / w 高（宽 150 时正好 60 高）
    let need: (CGFloat) -> CGFloat = { 9000 / $0 }
    let allBlank: (CGRect) -> Bool = { _ in true }

    check(TranslationPatchLayout.grow(source, within: bounds, avoiding: [], step: 4, isBlank: allBlank, heightNeeded: { _ in 50 }) == source,
          "原文框里放得下时底色块不变")

    let wide = TranslationPatchLayout.grow(source, within: bounds, avoiding: [], step: 4, isBlank: allBlank, heightNeeded: need)
    check(wide.minX == 20 && wide.minY == 20 && wide.height == 60 && abs(wide.width - 150) <= 1,
          "右边空白时应只向右扩到刚好放下（约 150 宽），高度不变，而不是铺满整个选区：\(wide)")

    // 右边 x=100…200 有一张图（非底色）：向右只能扩到图前并留出间距，剩下的向下扩
    let picture = CGRect(x: 140, y: 0, width: 60, height: 100)
    let notOverPicture: (CGRect) -> Bool = { !$0.intersects(picture) }
    let down = TranslationPatchLayout.grow(source, within: bounds, avoiding: [], step: 4, isBlank: notOverPicture, heightNeeded: need)
    check(down.maxX <= picture.minX - 2 && down.maxX > source.maxX, "向右扩时不能压住旁边的图片，并留出间距：\(down)")
    check(down.height > source.height && abs(down.height - need(down.width)) <= 4, "右边不够时应向下扩到放得下：\(down)")

    // 右边紧挨着另一个段落：不能压住它
    let neighbor = CGRect(x: 124, y: 20, width: 200, height: 60)
    let blocked = TranslationPatchLayout.grow(source, within: bounds, avoiding: [neighbor], step: 4, isBlank: allBlank, heightNeeded: need)
    check(!blocked.intersects(neighbor.insetBy(dx: 1, dy: 1)), "不能压住相邻段落的底色块：\(blocked)")
    check(blocked.width == source.width && blocked.height > source.height, "右边没空间时只向下扩：\(blocked)")

    // 四周都不是空白：保持原样，交给字号缩放兜底
    let nothing = TranslationPatchLayout.grow(source, within: bounds, avoiding: [], step: 4, isBlank: { _ in false }, heightNeeded: need)
    check(nothing == source, "四周都有内容时底色块不变：\(nothing)")

    // 不超出选区
    let tight = CGRect(x: 0, y: 0, width: 130, height: 90)
    let clipped = TranslationPatchLayout.grow(source, within: tight, avoiding: [], step: 4, isBlank: allBlank, heightNeeded: need)
    check(tight.contains(clipped), "扩展后不能超出选区：\(clipped)")
}
