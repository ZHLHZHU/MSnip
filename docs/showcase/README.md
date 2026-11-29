# MSnip 操作实录 · MSnip in action

## 把报错截图贴进终端 · Paste an annotated error into Terminal

鼠标悬停在 TypeScript 报错面板上，单击选中整个面板。框出 `reading 'map'`，加上箭头和说明，按 **⌘C**。切到终端按 **⌘V**，刚才那张 PNG 的路径就出现在 `claude` 命令里。

Hover over the TypeScript error to snap to its bounds. Mark the failing expression, copy the capture, then press **⌘V** in Terminal to insert the PNG path into the command.

![从报错吸附、圈记到终端粘贴图片路径 / From snapping to an error to pasting its PNG path](hero.gif)

[中文首图](hero.png) · [English GIF](hero-en.gif) · [English screenshot](hero-en.png)

## 截图翻译 · Translate in place

框选 Shop API 的「List orders」标题，以及介绍订单排序和游标分页的两段正文。按 **Y**，Apple 离线翻译在原位显示中文。按住鼠标读原文，松开回到译文。下方的 `GET /v1/orders` 请求示例留在选区外。

Select the heading and both paragraphs in the Shop API guide, then press **Y**. Hold the mouse button to compare the translation with the original. In the Chinese-to-English clip, the English text expands into the space to the right of the source column.

![框选订单列表文档并按住对照原文 / Translate the List orders guide and hold to compare](translate.gif)

[反向翻译 · Chinese → English](translate-en.gif)

## 公式识别 · Copy an equation as LaTeX

框选机器学习笔记中的 softmax 公式，按 **⇧T** 交给视觉大模型识别。在结果窗对照左侧原图和右侧预览，核对分式、求和上下限与下标，再点「复制」取得带 `$$` 的 LaTeX 源码。

Select the softmax equation and press **⇧T** to recognize it with a vision model. Check the fraction, summation limits and subscripts against the original, then copy the LaTeX with its display-math delimiters.

![视觉大模型识别 softmax 公式，核对预览并复制源码 / Recognize the softmax equation, check its preview and copy the LaTeX](latex.gif)

[English UI · Softmax to LaTeX](latex-en.gif)

## 一键打码 · Redact a configuration file

在终端运行 `cat .env`，框选输出并点击「一键隐码」。密钥、邮箱和手机号三处都被遮住，变量名仍可读。开发者场景中的配置、代码和文档均为虚构示例。

One click masks the demo API key, email address and phone number while keeping their variable names readable. All developer examples use fictional data.

[![终端配置中三项敏感值已遮盖 / Three sensitive values masked in a terminal](stills/redaction.png)](stills/redaction.png)

[English screenshot · Redacted terminal](stills/redaction-en.png)

## 更多操作 · More workflows

![滚动经过 18 个站点，右侧实时显示拼接进度 / Live stitching through 18 survey stations](scroll.gif)

[滚动拼接过程 / Live preview](stills/scroll-preview.png) · [完整长图 / Full stitched log](outputs/trail-log.png)

[▶ 北岭步道完整实录 · North Ridge tour (35 s)](tour.mp4)

| 时间 / Time | 操作 / Workflow | 截图 / Still |
| --- | --- | --- |
| 0:06 | 将三站巡检表复制为 Markdown / Copy a survey table as Markdown | [表格识字 / Table OCR](stills/ocr-table.png) |
| 0:17 | 暂存架多选后送入拼图 / Select two captures on the Shelf | [暂存架 / Shelf](stills/shelf-selection.png) |
| 0:23 | 逐页查看合并后的 PDF / Preview the merged PDF | [分页预览 / PDF pages](stills/pdf-pages.png) |
| 0:29 | 拖动手柄裁剪录屏 / Trim the recording with timeline handles | [时间轴 / Timeline](stills/trim-timeline.png) |

[![录屏时用红笔圈出火箭顶部 / Marking the rocket during recording](apollo-11/stills/recording-ink.jpg)](apollo-11/tour.mp4)

[▶ 阿波罗 11 号录屏与识字 · Apollo 11 tour (18 s)](apollo-11/tour.mp4)

发射照片与任务日期来自 NASA，录屏与圈记由 MSnip 项目制作。Launch photo and mission dates courtesy of NASA. Recordings and annotations by MSnip. [NASA · Apollo 11](https://www.nasa.gov/mission/apollo-11/)

[项目首页](../../README.md) · [English project README](../../README_EN.md)
