import CoreGraphics
import Foundation
import MSnipCore

/// 行标签配对：旁白读控件名称靠它，配错了会把别的设置项名字读给用户
func testRowLabelMatcher() {
    typealias C = RowLabelMatcher.Candidate
    let toggle = CGRect(x: 600, y: 17, width: 38, height: 22) // 一行 56pt 高，开关居中

    // 1) 单行：左侧唯一标签
    check(RowLabelMatcher.bestLabel(for: toggle, among: [C(frame: CGRect(x: 16, y: 19, width: 120, height: 18), fontSize: 13.5)]) == 0,
          "同一行左侧的标签应配给开关")

    // 2) 主副两行：主标题字号大，优先于副标题（即使副标题中线更近）
    let title = C(frame: CGRect(x: 16, y: 9, width: 160, height: 18), fontSize: 13.5)
    let subtitle = C(frame: CGRect(x: 16, y: 28, width: 300, height: 16), fontSize: 12)
    check(RowLabelMatcher.bestLabel(for: toggle, among: [subtitle, title]) == 1, "主副两行时取主标题")

    // 3) 上下相邻两行：只取与控件同一行的
    let rowAbove = C(frame: CGRect(x: 16, y: -30, width: 120, height: 18), fontSize: 13.5)
    let rowBelow = C(frame: CGRect(x: 16, y: 64, width: 120, height: 18), fontSize: 13.5)
    check(RowLabelMatcher.bestLabel(for: toggle, among: [rowAbove, rowBelow]) == nil, "上下行的标签不能配给这一行的控件")

    // 4) 一行两个控件：滑块取紧挨着它的「质量」，而不是行首的「格式」
    let slider = CGRect(x: 520, y: 17, width: 200, height: 22)
    let format = C(frame: CGRect(x: 16, y: 19, width: 60, height: 18), fontSize: 13.5)
    let quality = C(frame: CGRect(x: 440, y: 19, width: 60, height: 18), fontSize: 13.5)
    check(RowLabelMatcher.bestLabel(for: slider, among: [format, quality]) == 1, "同一行有两个标签时取离控件最近的")

    // 5) 控件右侧的状态文字不能当名称；空尺寸（未排版）的标签忽略
    let statusRight = C(frame: CGRect(x: 650, y: 19, width: 120, height: 18), fontSize: 13.5)
    let unsized = C(frame: CGRect(x: 16, y: 19, width: 0, height: 0), fontSize: 13.5)
    check(RowLabelMatcher.bestLabel(for: toggle, among: [statusRight, unsized]) == nil, "右侧状态文字与未排版的标签都不配对")

    // 6) 太远的不算（跨卡片的另一栏）
    check(RowLabelMatcher.bestLabel(for: toggle, among: [C(frame: CGRect(x: -400, y: 19, width: 60, height: 18), fontSize: 13.5)]) == nil,
          "离控件太远的标签不配对")
}
