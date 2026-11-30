# MSnip 操作实录 · MSnip in action

## 把报错截图贴进终端 · Paste an annotated error into Terminal

鼠标悬停在 TypeScript 报错面板上，单击选中整个面板。框出 `reading 'map'`，加上箭头和说明，按 **⌘C**。切到终端按 **⌘V**，刚才那张 PNG 的路径就出现在 `claude` 命令里。

Hover over the TypeScript error to snap to its bounds. Mark the failing expression, copy the capture, then press **⌘V** in Terminal to insert the PNG path into the command.

![从报错吸附、圈记到终端粘贴图片路径 / From snapping to an error to pasting its PNG path](hero.gif)

[中文首图](hero.png) · [English GIF](hero-en.gif) · [English screenshot](hero-en.png)

## 从菜单栏到沿岸图册 · From the menu bar to a coastal atlas

在 MSnip 1.2.0 中实录。「最近截图」、暂存架、拼图和区域录屏里用的都是同一组三张虚构的沿岸地图。最后一列可以打开成品。

Recorded in MSnip 1.2.0. The three fictional maps in Recent Screenshots also appear on the Shelf, in the collage and as tabs you can click while recording.

| 操作 / Workflow | 中文界面 | English UI | 成品 / Result |
| --- | --- | --- | --- |
| 单击麦截图标展开完整菜单，悬停「最近截图」查看三张缩略图 / Open the MSnip menu and hover over Recent Screenshots to see all three thumbnails | [菜单栏与最近截图](menu-bar.webp) | [Menu bar and recent screenshots](menu-bar-en.webp) | — |
| 鼠标碰顶，按 ⌘ 点选三张图 / Open the Shelf from the top edge and ⌘-click three maps in order | [暂存架](top-shelf.webp) | [Top Shelf](top-shelf-en.webp) | — |
| 从横排切到网格并保存 / Switch from a row to a grid and save | [多图拼接](collage.webp) | [Image collage](collage-en.webp) | [中文 PNG](outputs/coast-atlas.png) · [English PNG](outputs/coast-atlas-en.png) |
| 框选、切换图页、裁剪首尾 / Record two tab changes and trim both ends | [区域录屏](record-and-trim.webp) | [Record and trim](record-and-trim-en.webp) | [中文 MP4](outputs/coast-atlas.mp4?raw=true) · [English MP4](outputs/coast-atlas-en.mp4?raw=true) |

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

![截取三站巡检表，复制表格，再粘贴进 Markdown 笔记 / Copy a three-station survey into a Markdown note](table-ocr.webp)

[English UI · Copy Table and paste into a note](table-ocr-en.webp) · [粘贴后的表格](outputs/field-notes.md) · [English Markdown result](outputs/field-notes-en.md)

![滚过 18 个站点，右侧预览逐步变长，最后显示导出的长图 / Live stitching through 18 stations and the exported PNG](scrolling-capture.webp)

[滚动拼接过程 / Live preview](stills/scroll-preview.png) · [完整长图 / Full stitched log](outputs/trail-log.png)

**北岭步道完整实录 · North Ridge tour (35 s)**

![北岭步道从截图标注到录屏裁剪 / Full North Ridge workflow from annotation to video trimming](north-ridge-tour.webp)

[下载 MP4 / Download MP4](tour.mp4?raw=true)

| 时间 / Time | 操作 / Workflow | 截图 / Still |
| --- | --- | --- |
| 0:06 | 将三站巡检表复制为 Markdown / Copy a survey table as Markdown | [表格识字 / Table OCR](stills/ocr-table.png) |
| 0:17 | 暂存架多选后送入拼图 / Select two captures on the Shelf | [暂存架 / Shelf](stills/shelf-selection.png) |
| 0:23 | 逐页查看合并后的 PDF / Preview the merged PDF | [分页预览 / PDF pages](stills/pdf-pages.png) |
| 0:29 | 拖动手柄裁剪录屏 / Trim the recording with timeline handles | [时间轴 / Timeline](stills/trim-timeline.png) |

**录屏画笔 · Draw while recording**

![录制时用红笔圈出火箭，再看导出的 MP4 / Circle the rocket and see the same mark in the exported clip](apollo-11/recording-ink.webp)

[查看录制工具栏 / Recording toolbar still](apollo-11/stills/recording-ink.jpg)

**阿波罗 11 号完整实录 · Apollo 11 tour (18 s)**

![阿波罗 11 号录屏圈画、裁剪和日期识字 / Full Apollo 11 drawing, trimming and date recognition workflow](apollo-11/apollo-11-tour.webp)

[下载 MP4 / Download MP4](apollo-11/tour.mp4?raw=true)

发射照片与任务日期来自 NASA，录屏与圈记由 MSnip 项目制作。Launch photo and mission dates courtesy of NASA. Recordings and annotations by MSnip. [NASA · Apollo 11](https://www.nasa.gov/mission/apollo-11/)

[项目首页](../../README.md) · [English project README](../../README_EN.md)
