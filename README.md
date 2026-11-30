<div align="center">

<img src="docs/msnip-icon.png" width="112" alt="MSnip 图标">

# MSnip（麦截）

<sub>麦截，取「Mac 截图」的谐音</sub>

**不到 3 MB 的原生 macOS 截图工具**

截图标注 · 桌面贴图 · 滚动长截图 · 暂存架与拼图 · GIF / MP4 录屏 · OCR · 翻译 · 公式识别<br/>
都在一个菜单栏应用里。截图默认不出本机，源码公开，个人免费。

<p>
  <a href="https://github.com/xy-tuoren/MSnip/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/xy-tuoren/MSnip?style=flat-square&label=release&color=0C6EF3"></a>
  <a href="https://github.com/xy-tuoren/MSnip/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/xy-tuoren/MSnip/ci.yml?style=flat-square&label=CI"></a>
  <a href="https://github.com/xy-tuoren/MSnip/stargazers"><img alt="Stars" src="https://img.shields.io/github/stars/xy-tuoren/MSnip?style=flat-square&color=E3B341"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-111827?style=flat-square&logo=apple&logoColor=white">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-native-F05138?style=flat-square&logo=swift&logoColor=white">
  <img alt="App size under 3 MB" src="https://img.shields.io/badge/app_size-%3C3_MB-6366F1?style=flat-square">
  <img alt="Idle CPU 0%" src="https://img.shields.io/badge/idle_CPU-0%25-0EA5E9?style=flat-square">
  <img alt="Zero dependencies" src="https://img.shields.io/badge/dependencies-0-10B981?style=flat-square">
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-PolyForm_Noncommercial-D97706?style=flat-square"></a>
  <a href="https://linux.do/"><img alt="LINUX DO" src="https://img.shields.io/badge/LINUX_DO-Community-1677FF?style=flat-square"></a>
</p>

[**⬇️ 下载最新版**](https://github.com/xy-tuoren/MSnip/releases/latest) · [对比](#和常见截图工具比较) · [操作实录](#操作实录) · [安装](#安装) · [功能](#功能) · [快捷键](#快捷键) · [常见问题](#常见问题) · [English](README_EN.md)

</div>

<br/>

[![按 ⌥A 截下 TypeScript 报错面板，框出出错的表达式并加上箭头和说明，复制后在终端按 ⌘V，贴出的是这张截图的文件路径](docs/showcase/hero.gif)](docs/showcase/README.md)

<p align="center"><sub>截下报错并标注，复制后在终端按 <code>⌘V</code>，贴出的是图片路径，Claude Code、Codex 可以直接读取。<a href="docs/showcase/README.md">更多操作实录</a></sub></p>

## 为什么用 MSnip

- 复制截图后，在支持的终端（含 IDE 内置终端）按 `⌘V`，就能**把图片路径贴给 Claude Code 或 Codex**，让助手直接读图。在微信、Slack 或浏览器里，同一快捷键贴出的是图片。
- **小而全**：Apple 芯片版不到 3 MB，待机 CPU 为 0，不做后台轮询，截完立即释放内存，只用 macOS 自带的框架。截图、贴图、长截图、录屏、OCR、翻译和公式识别都在一个菜单栏应用里。
- **发图前一键打码**：在本机识别选区里的 API Key / JWT、邮箱、手机号、身份证号、IP 地址和银行卡号，一键打上马赛克，`⌘Z` 撤回。再配上箭头、序号和聚光灯，写文档、提 bug 一次标完。
- **读外文、抄公式**：截一下就能识字或原位翻译，表格转成 Markdown，公式转成 LaTeX。默认用 Apple 离线 OCR 和离线翻译，也能接入 OpenAI、Claude、Gemini、DeepSeek 等大模型，或百度、腾讯、有道、DeepL。
- **贴图、暂存架和拼图**：截图可以钉在桌面上对照，能直接划词，也能让鼠标穿透。鼠标移到屏幕顶边会滑出暂存架，多选几张就能拼成一张图或合并成 PDF。
- **长截图与录屏**：支持纵向和横向滚动长截图。MP4 / GIF 录屏能录系统声音、显示点击和按键、边录边画，MP4 录完还能裁剪首尾。
- **源码公开，无遥测**：没有账号和埋点，截图和识别默认都在本机完成，API Key 可以存进系统钥匙串。

## 和常见截图工具比较

> 根据各产品官网整理（2026 年 11 月下旬），价格按官网原价。「—」表示官网没有提到或明确不支持。如有出入，欢迎[提 Issue](https://github.com/xy-tuoren/MSnip/issues) 指正。

| | macOS 自带 | Shottr | Snipaste | CleanShot X | PixPin | **MSnip** |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **价格** | 免费 | 可免费使用，买断 $12 | 个人免费，Pro $8.99 起 | 买断 $35（含 1 年更新） | 基础免费，会员 ¥80/年 | **个人与非商用免费** |
| **平台** | macOS | macOS | Windows / macOS / Linux | macOS | Windows / macOS | macOS |
| **源码公开** | — | — | — | — | — | **✓** |
| **桌面贴图** | — | ✓ | ✓ | ✓ | ✓ | **✓** |
| **滚动长截图** | — | ✓ | — | ✓ 纵向 + 横向 | ✓ | **✓ 纵向 + 横向** |
| **录屏** | ✓ 视频 | — | — | ✓ 视频 + GIF | ✓ 视频 + GIF | **✓ MP4 + GIF，MP4 可裁剪** |
| **文字识别（OCR）** | 用「预览」打开后可用 | ✓ | ✓ Pro | ✓ | ✓ | **✓ 离线，也可接云服务** |
| **截图翻译** | 用「预览」打开后可用 | — | — | — | ✓ 会员 | **✓ 离线，也可接大模型** |
| **公式转 LaTeX** | — | — | — | — | ✓ 会员 | **✓ 需自配识别服务** |
| **自动识别并打码敏感信息** | — | — | — | — | ✓ | **✓** |
| **终端里粘贴为图片路径** | — | — | — | — | — | **✓** |

**怎么选**

- **只要截图、标注、偶尔贴图**：macOS 自带或 Snipaste 就够用。
- **要原生小巧，再加长截图和 OCR**：Shottr 也很小（官网标注约 2.5 MB），但官网没有列出录屏和翻译。
- **要云端分享和团队协作**：CleanShot X 自带云空间与分享链接，这是 MSnip 没有的。
- **Windows 和 Mac 都要用**：Snipaste、PixPin 两边都有，MSnip 只支持 macOS。
- **MSnip 适合**：想在一个不到 3 MB 的原生应用里同时用上录屏、离线 OCR 与翻译、公式识别和自动打码，或者经常把截图贴给 Claude Code、Codex 这类终端里的 AI 助手；源码公开，没有账号和遥测。

**体积与资源**：MSnip 只用 macOS 自带的框架，Apple 芯片版安装包不到 3 MB，待机 CPU 为 0；用 Electron、Qt 等跨平台框架打包的工具要自带运行时或浏览器内核，体积通常大得多，Electron 应用还会常驻多个后台进程。

此外，MSnip 还有顶部暂存架、拼图与合并 PDF、表格转 Markdown，以及支持多种协议、可设主备切换的大模型翻译。

## 操作实录

以下动图均为 MSnip 实录。步道记录、图册、录屏色卡、代码和配置都是演示用的示例。

[原位翻译](#原位翻译) · [公式识别](#公式识别) · [一键打码](#一键打码) · [表格识字](#表格识字) · [滚动长截图](#滚动长截图)<br/>
[从菜单栏找回最近截图](#从菜单栏找回最近截图) · [暂存架多选](#顶部暂存架) · [多图拼接](#多图拼接) · [录屏与裁剪](#录屏与裁剪) · [边录边画](#边录边画)

### 原位翻译

框选英文文档按 `Y`，Apple 离线翻译把译文放回原文所在的位置。按住鼠标可以对照原文，松开回到译文。

![框选英文 API 文档按 Y，中文译文按原来的段落位置显示，按住鼠标时显示原文](docs/showcase/translate.gif)

### 公式识别

框选公式按 `⇧T`，交给视觉大模型识别成 LaTeX。结果窗左边是原图，右边是实时预览和源码，核对无误后一键复制。

![框选 softmax 公式按 ⇧T，结果窗左侧是原图，右侧是公式预览和 LaTeX 源码](docs/showcase/latex.gif)

### 一键打码

框选终端里 `cat .env` 的输出，点一下打码，密钥、邮箱和手机号都被遮住，变量名照样看得清。

![终端 .env 输出中的 API Key、邮箱和手机号已被马赛克遮住](docs/showcase/stills/redaction.png)

### 表格识字

按 `⌥A` 框住表格，再按 `⌘O` 打开识字窗口。点「复制表格」，在笔记里按 `⌘V`，三个站点的名称、高度和里程就按原来的行列排成了 Markdown 表格。

![框选三站巡检表，在识字窗口点「复制表格」，把三列数据粘贴到 Markdown 笔记](docs/showcase/table-ocr.webp)

### 滚动长截图

按 `⌥E` 框住要截的列表，向下滚动，右侧的长图预览会跟着变长。下面这份巡检日志跨了好几屏，拼好后 18 个站点在一张图里，表头只保留一次。[查看完整长图（832 × 1688 PNG）](docs/showcase/outputs/trail-log.png)

![北岭日志滚到第 18 站，右侧同步拼接，最后展示导出的整张长图及首尾细节](docs/showcase/scrolling-capture.webp)

<a name="菜单栏入口"></a>
<a name="从菜单栏打开暂存架"></a>

### 从菜单栏找回最近截图

单击 Mac 菜单栏右侧的**麦截图标**，就能看到截图、识字、录屏和拼图等入口。把指针移到**最近截图**，右侧会列出每张图的缩略图、截图时间和像素尺寸。单击其中一张，就能把它复制到剪贴板。

![单击麦截图标展开完整菜单，指针滑到「最近截图 (3)」并停住，右侧显示三张地图的缩略图、时间和尺寸](docs/showcase/menu-bar.webp)

### 顶部暂存架

鼠标移到屏幕顶边稍停，暂存架就会滑出。按住 `⌘` 依次点「防波堤」「潮汐池」「瞭望台」，三张图上出现的 1、2、3 就是它们的拼接顺序。

![鼠标碰顶呼出暂存架，依次选中三张地图，右侧出现「拼图 (3)」按钮](docs/showcase/top-shelf.webp)

### 多图拼接

点暂存架上的「拼图 (3)」，三张图按刚才的顺序横向排开。切到「网格」就能预览两列布局，再点「保存」导出 PNG。切到「多页 PDF」，可以把三张截图合并成一份 PDF，每张占一页。[查看拼好的图册（PNG）](docs/showcase/outputs/coast-atlas.png)

![拼图窗口将三张沿岸地图从横排切到双列网格，然后点保存](docs/showcase/collage.webp)

### 录屏与裁剪

按 `⌥R` 框住测试卡，按 `↩` 开始录制。依次点「铜橙」和「靛蓝」，两次换色都会录下来。点剪刀打开时间轴，拖动两端的蓝色手柄剪掉首尾，再保存 MP4。

![框选测试卡，录下从苔绿到铜橙再到靛蓝的变化，随后在时间轴上裁剪首尾](docs/showcase/record-and-trim.webp)

想跟着试，可以下载测试页，解压后用浏览器打开 HTML 文件。[下载离线测试页（ZIP）](docs/showcase/recording-test.zip?raw=true) · [下载裁好的 MP4（约 8 秒）](docs/showcase/outputs/swatch-recording.mp4?raw=true)

### 边录边画

点录制控制栏上的画笔，按住 `⇧` 拖动，笔迹就会留在画面上。图中圈出的是靛蓝的色值 `#345BC4`。后半段回放导出的 MP4，可以看到相同的笔迹。

![用麦截画笔圈住靛蓝的色值，接着回放导出的视频，同一笔画保留在画面中](docs/showcase/recording-ink.webp)

### 设置窗口（明亮模式）

<details name="msnip-settings" open>
<summary>外观、语言与截图保存位置</summary>
<p align="center">
  <a id="msnip-settings-general" name="user-content-msnip-settings-general"></a>
  <strong aria-current="true">通用</strong> ·
  <a href="#user-content-msnip-settings-shortcuts">快捷键</a> ·
  <a href="#user-content-msnip-settings-ocr">识字与翻译</a> ·
  <a href="#user-content-msnip-settings-services">模型与服务</a>
</p>
<p align="center"><img src="docs/msnip-settings.png" width="760" alt="明亮模式下的通用设置页，显示外观、语言与截图保存位置"/></p>
</details>

<details name="msnip-settings">
<summary>全局热键与截图内按键</summary>
<p align="center">
  <a id="msnip-settings-shortcuts" name="user-content-msnip-settings-shortcuts"></a>
  <a href="#user-content-msnip-settings-general">通用</a> ·
  <strong aria-current="true">快捷键</strong> ·
  <a href="#user-content-msnip-settings-ocr">识字与翻译</a> ·
  <a href="#user-content-msnip-settings-services">模型与服务</a>
</p>
<p align="center"><img src="docs/msnip-settings-shortcuts.png" width="760" alt="明亮模式下的快捷键设置页，显示全局热键与截图内按键"/></p>
</details>

<details name="msnip-settings">
<summary>截图翻译、文字识别与 LaTeX 公式识别</summary>
<p align="center">
  <a id="msnip-settings-ocr" name="user-content-msnip-settings-ocr"></a>
  <a href="#user-content-msnip-settings-general">通用</a> ·
  <a href="#user-content-msnip-settings-shortcuts">快捷键</a> ·
  <strong aria-current="true">识字与翻译</strong> ·
  <a href="#user-content-msnip-settings-services">模型与服务</a>
</p>
<p align="center"><img src="docs/msnip-settings-ocr.png" width="760" alt="明亮模式下的识字与翻译设置页，显示截图翻译、文字识别与 LaTeX 公式识别"/></p>
</details>

<details name="msnip-settings">
<summary>翻译服务列表与当前选用的引擎</summary>
<p align="center">
  <a id="msnip-settings-services" name="user-content-msnip-settings-services"></a>
  <a href="#user-content-msnip-settings-general">通用</a> ·
  <a href="#user-content-msnip-settings-shortcuts">快捷键</a> ·
  <a href="#user-content-msnip-settings-ocr">识字与翻译</a> ·
  <strong aria-current="true">模型与服务</strong>
</p>
<p align="center"><img src="docs/msnip-settings-services.png" width="760" alt="明亮模式下的模型与服务设置页，显示翻译服务列表与当前选用的引擎"/></p>
</details>

## 安装

### Homebrew（推荐）

```bash
brew tap xy-tuoren/msnip https://github.com/xy-tuoren/MSnip
brew install --cask xy-tuoren/msnip/msnip
```

以后升级用 `brew upgrade --cask msnip`。Homebrew 7 起第三方仓库默认不受信任，第一次安装要写完整名称（会自动信任）；如果升级时提示 untrusted tap，运行一次 `brew trust xy-tuoren/msnip`。

### 直接下载

在 [Releases](https://github.com/xy-tuoren/MSnip/releases/latest) 下载：

- `MSnip-v*-macOS-arm64.zip`：Apple 芯片（M1 及更新）版（约 1.4 MB）
- `MSnip-v*-macOS-x86_64.zip`：Intel 芯片版（约 1.7 MB）

不确定自己的 Mac 是哪种芯片：点屏幕左上角的苹果菜单 ›「关于本机」，「芯片」一栏写着 Apple M 开头的就是 Apple 芯片，「处理器」一栏写着 Intel 的就是 Intel。用 Homebrew 安装会自动选对。

解压后拖进「应用程序」文件夹即可。安装包目前还没有经过 Apple 公证，首次打开如果提示「已损坏」或「无法验证开发者」，在终端执行一次：

```bash
xattr -cr /Applications/MSnip.app
```

用 Homebrew 安装不需要这一步。

> [!IMPORTANT]
> 官方下载渠道只有 GitHub Releases 和 Homebrew。MSnip 对个人免费，如果你在别处为它付过钱，请向卖家申请退款。

### 从源码编译

需要 Xcode Command Line Tools（`xcode-select --install`）：

```bash
git clone https://github.com/xy-tuoren/MSnip.git
cd MSnip
bash scripts/install.sh --rebuild
```

> [!TIP]
> 经常自己编译的话，先运行一次 `bash scripts/setup-cert.sh` 生成本机固定的签名证书，以后升级就不用重新授予「屏幕录制」和「辅助功能」权限。

### 系统要求

- macOS 14 Sonoma 及以上，Apple 芯片和 Intel 都支持；Apple 离线翻译需要 macOS 15+。macOS 12–13 的用户请继续使用 [v1.0.0](https://github.com/xy-tuoren/MSnip/releases/tag/v1.0.0)。
- 权限：**屏幕录制**（必需）；**辅助功能**（可选，用于控件级吸附、识别编辑器内置终端和接管冲突的快捷键）。
- 界面语言：简体中文 / English，默认跟随系统，可在「设置 › 通用 › 界面语言」切换。

## 30 秒上手

MSnip 只待在菜单栏里，不占程序坞。

1. **截图并贴给 AI**：按 `⌥A`，鼠标移动时会自动吸附窗口、卡片和按钮（滚轮或 `[` `]` 切换层级），单击确定选区，双击完成复制。到终端或 Claude Code 里按 `⌘V` 贴出图片路径，到微信或文档里按 `⌘V` 贴出图片。
2. **打码后再发**：框选后点工具栏上的隐私打码按钮，敏感信息会自动被遮住，误遮了按 `⌘Z`。
3. **钉在桌面对照**：截图后按 `P` 钉到桌面。鼠标推到屏幕顶边打开暂存架，`⌘ + 单击` 多选几张，就能拼图或合并 PDF。
4. **录屏并裁剪**：按 `⌥R` 框选区域开始录制，可以边录边画。MP4 录完点剪刀按钮，拖动首尾即可裁剪。

## 功能

### 截图与选区

- **自动吸附**：识别程序坞、菜单栏、窗口、按钮等控件，以及边缘闭合的卡片区域，并过滤网页和 Electron 应用里看不见的包装层；在同一按钮内快速移动时高亮保持稳定。扫过相邻控件的缝隙时，确认新目标后直接换框，单击按落点选取。滚轮或 `[` `]` 在「控件 ↔ 区域 ↔ 窗口 ↔ 全屏」之间切换，按 `F` 对齐底层窗口。
- **延时截图**（`⌥W`，1–60 秒）：带倒计时圆环，适合截右键菜单和悬停状态；点击圆环立即截图，`Esc` 取消。
- **截取当前全屏**（`⌥S`）：截鼠标所在的显示器，默认动作可以设成复制、保存或两者都做。
- **单窗口截图**（`⇧↩`）：去掉背景，导出带 macOS 原生透明阴影的窗口图。
- **圆角与外发光**（`B` / `G`）：选区右上角的两个圆钮可以拖动或滚轮调节圆角和外发光强度。
- **导出**：支持 PNG / JPG / HEIC / AVIF / BMP / TIFF，高分屏截图可以按 1× 保存，文件名支持模板（如 `MSnip-{date}-{time}-{w}x{h}`）。保存、录屏完成或一键全屏后，屏幕右下角会弹出可点击的速览卡，普通框选复制默认不打扰；也可以在「设置 › 通用」里改成每次都弹，或者关掉。

### 标注与打码

- **12 种标注**：矩形、椭圆、箭头、直线、画笔、荧光笔、自增序号 `①②③`、马赛克、高斯模糊、聚光灯、文字、橡皮擦。
- **隐私打码**：本机识别 API Key / JWT、邮箱、手机号、18 位身份证号、IPv4 地址和银行卡号并自动遮盖，`⌘Z` 一步撤回。
- **编辑**：标注可以选中后拖动控制柄调整，支持 `⌘C` / `⌘V` 复制粘贴、`⌘D` 原地复制（序号自动递增），最多 100 步撤销 / 重做。

### 贴图、暂存架与拼图

- **桌面贴图**：可调外发光边框，8 个方向缩放，原图上直接划词（实况文本），`⌘ + 拖拽` 把图片当文件拖进聊天窗口或访达，`P` 开启鼠标穿透，多张贴图拖动时会互相吸附对齐。
- **顶部暂存架**：鼠标贴住屏幕顶边稍作停留即可展开，拖文件到顶边会立即弹出，也可以用快捷键切换或设为常驻。暂存最近的截图、录屏、文件和文字，支持点击复制、二次标注、`⌘ + 单击` 按顺序多选和拖出分享。
- **拼图与 PDF**：多张图片可以自由排序后拼成一张（横排、竖排、2–4 列网格，可调画幅、间距、圆角、阴影、背景和水印，也能在画布里直接标注），或者合并成多页 PDF。

### 长截图与录屏

- **滚动长截图**（`⌥E` / 截图时按 `L`）：支持向下和向右两个方向，自动去掉固定的顶栏、底栏和侧边栏，`⌘Z` 撤回上一段，拼接错位时会自动纠正。
- **录屏**（`⌥R` / 截图时按 `V`）：
  - MP4 使用硬件 H.264 编码，清晰度可选标准 / 高清 / 原画（Retina 1:1），帧率可选 30 / 60 / 跟随屏幕刷新率；
  - 可以录制系统声音，显示点击波纹和按键提示，录制中能用红笔或激光笔标注；
  - MP4 录完在裁剪窗口里拖动首尾即可无损裁剪，支持空格播放；
  - GIF 分轻巧 / 标准 / 高清三档，录制时边录边写入磁盘，长时间录制也不会占满内存。

### OCR、翻译与公式（`⌥F` / `⌥D`）

- **翻译**：支持段落级原位翻译和双栏流式翻译。macOS 15+ 可以使用 Apple 离线翻译；大模型支持 OpenAI Chat / Responses、Anthropic Messages、Gemini 四种协议，以及 DeepSeek、智谱、通义、豆包、Kimi、Ollama 和自定义中转，可设置主备切换；传统服务支持腾讯、百度、有道、DeepL。
- **OCR**：原位划词、双栏对照、静默复制三种模式。除 Apple 离线识别外，还支持视觉大模型、百度、腾讯、有道和自定义 HTTP 接口（兼容 Umi-OCR、PaddleOCR、RapidOCR）。表格可以转成 Markdown / TSV，也能识别二维码和条形码。
- **公式**：支持视觉大模型、SimpleTex、Mathpix 和离线基础识别（离线只认得简单的行内符号，分式、上下标、希腊字母请用前三种），结果用 MathML 即时预览，联网时用 KaTeX 精排。

### 自动化

支持 Raycast、Alfred、快捷指令和 Shell 脚本调用：

```bash
open "msnip://capture"     # 也支持 translate、ocr、silent-ocr、shelf、long、record、pin、settings
```

已经运行的 MSnip 也能用 `MSnip --enter=ocr|shelf|long|video|pin` 唤起。出于安全考虑，外部触发的全屏截图不会静默完成，而是先打开截图界面让你确认，避免其他程序借用 MSnip 的屏幕录制权限。

## 快捷键

### 全局快捷键

内置 4 套预设，也可以自由录制；设置里能扫描并接管与其他应用冲突的快捷键。

| 动作 | 左手双键（默认） | 数字双键 | F 键单键 | 经典三键 |
| :--- | :---: | :---: | :---: | :---: |
| **区域截图** | `⌥A` | `⌃1` | `F1` | `⌃⌘A` |
| **桌面贴图** | `⌥T` | `⌃2` | `F2` | `⌃⌘T` |
| **截取当前全屏** | `⌥S` | `⌃3` | `F3` | `⌃⌘S` |
| **截图翻译** | `⌥D` | `⌃4` | `F4` | `⌃⌘D` |
| **滚动长截图** | `⌥E` | `⌃5` | `F5` | `⌃⌘E` |
| **区域录屏（GIF / MP4）** | `⌥R` | `⌃6` | `F6` | `⌃⌘R` |
| **延时截图** | `⌥W` | `⌃7` | `F7` | `⌃⌘W` |
| **快捷识字（OCR）** | `⌥F` | `⌃8` | `F8` | `⌃⌘G` |
| **顶部暂存架** | `⌥Q` | `⌃9` | `F9` | `⌃⌘K` |
| 公式识别 / 显隐贴图 / 重截上次选区 | 可自由绑定 | 可自由绑定 | 可自由绑定 | 可自由绑定 |

<details>
<summary><b>截图界面与桌面贴图里的快捷键</b></summary>

#### 截图界面（单键都可以在设置里修改）

| 按键 / 手势 | 功能 |
| :--- | :--- |
| 移动鼠标 / 滚轮 / `[` `]` | 自动吸附，并在「控件 ↔ 区域 ↔ 窗口 ↔ 全屏」之间切换 |
| `Enter` / `C` / 双击选区 | 复制到剪贴板并完成（`⇧⌘C` / `⌥↩` 强制附带临时文件路径） |
| `S` / `⌘S`（加 `⇧` 为另存为） | 保存到默认目录 / 弹出另存为窗口 |
| `P` | 钉到桌面 |
| `F` / `⇧↩`（加 `⌥` 为单窗口） | 对齐底层窗口 / 截取带阴影的单窗口 |
| `B` / `G`（或右上角圆钮滚轮） | 调节圆角 / 调节外发光（加 `⌥` 归零） |
| `1`–`9` / `R` `A` `D` `W` `N` `M` `E` | 矩形 / 椭圆、箭头、画笔 / 荧光笔、文字、序号、马赛克 / 模糊、聚光灯、橡皮擦 |
| `T` / `⇧T` / `Y` | 原位识字 / 公式识别 / 原位翻译（加 `⌥` 打开双栏窗口） |
| `L` / `V` | 滚动长截图 / 区域录屏 |
| `Z` / `X` / `I` / `Tab` | 像素测距 / 复制坐标 / 取色 / 切换色值格式 |

#### 桌面贴图

| 按键 / 手势 | 功能 |
| :--- | :--- |
| 拖动四角或四边 | 等比缩放 |
| 滚轮 / `⌘ + 滚轮` / `⌥ + 滚轮` | 缩放 / 透明度 / 外发光强度 |
| 划词 / 拖动空白处 / `⌥ + 拖动` | 选取原图文字；拖动时自动吸附对齐（按住 `⌥` 临时关闭） |
| `⌘ + 拖拽` | 把图片当作 `.png` 文件拖进聊天窗口、浏览器或访达 |
| `⌘S` / `⇧⌘S` / 悬浮条上的 `↓` | 保存到默认目录 / 另存为 |
| `E` / `C` / `R` / `H` / `P` | 标注 / 裁剪 / 顺时针旋转 90° / 水平翻转 / 鼠标穿透 |
| `T` / `Y` / `Esc` 或双击空白处 | 提取文字 / 翻译 / 关闭贴图 |

</details>

## 常见问题

<details>
<summary><strong>首次打开提示「已损坏，无法打开」或「无法验证开发者」？</strong></summary>

安装包目前还没有经过 Apple 公证，macOS 会给从浏览器下载的文件加上隔离标记。在终端执行一次 `xattr -cr /Applications/MSnip.app` 就能正常打开。用 Homebrew 安装或从源码编译不会遇到这个提示。

</details>

<details>
<summary><strong>升级后需要重新授予「屏幕录制」和「辅助功能」权限吗？</strong></summary>

日常使用和重启电脑都不会丢失权限。如果你经常从源码重新编译，先运行一次 `bash scripts/setup-cert.sh` 生成本机固定证书，之后每次 `bash scripts/install.sh --rebuild` 升级都不用重新授权。

</details>

<details>
<summary><strong>会联网、上传截图或收集数据吗？</strong></summary>

不会上传截图，也不收集任何数据。MSnip 没有账号、没有埋点。截图、标注、打码、Apple 离线 OCR、二维码识别、长截图、录屏和 Apple 离线翻译都在本机完成。只有三种情况会发出网络请求：

- 你在「设置 › 模型与服务」里配置了云端翻译、OCR 或公式服务并使用时，请求直接发往你填写的接口；
- 打开公式识别结果窗口时，会从 jsDelivr 下载固定版本、带完整性校验的 KaTeX 排版脚本，不上传任何公式内容；没有网络时自动改用离线 MathML 显示；
- 检查更新：每天最多一次向 GitHub 读取最新的公开版本号，请求里只有 MSnip 的版本号；有新版本时菜单顶部会出现「更新到 …」。也可以随时点设置窗口左上角的版本号手动检查；不需要自动检查的话，在「设置 › 通用」关掉「自动检查更新」。

为了方便排查问题，MSnip 会在本机 `~/Library/Logs/MSnip` 记录运行事件和错误码（不含截图、识别或翻译内容、密钥与接口地址，总量约 1 MB 以内），只有你在「设置 › 通用」里点「复制诊断信息」时才会被复制出来。

</details>

<details>
<summary><strong>已经装了 Snipaste / PixPin 等截图工具，会冲突吗？</strong></summary>

可能会抢同一组快捷键。MSnip 的「设置 › 快捷键」可以扫描冲突，并让 MSnip 优先接管，也可以换成另一套预设或自己录制。

</details>

<details>
<summary><strong>为什么只有不到 3 MB？</strong></summary>

很多截图工具会自带 Electron / Qt 运行时、浏览器内核或 `ffmpeg`。MSnip 只用 macOS 自带的框架（AppKit、ScreenCaptureKit、Vision、VideoToolbox、Accelerate、Translation），编译时按体积优化并裁掉无用符号，应用图标也是程序生成的 68 KB 矢量图。打包脚本会检查体积，超过上限就不允许出包。

</details>

<details>
<summary><strong>可以商用吗？为什么不是 MIT？</strong></summary>

MSnip 采用 PolyForm Noncommercial 1.0.0 协议：源码公开，个人学习、研究和非商业使用免费，但不允许直接售卖、换皮分发或集成到付费产品里。需要商业授权请[提 Issue](https://github.com/xy-tuoren/MSnip/issues) 联系作者。

</details>

## 反馈与支持

- 遇到问题或有想法，欢迎[提 Issue](https://github.com/xy-tuoren/MSnip/issues)。附上「设置 › 通用 › 复制诊断信息」的内容能更快定位问题。
- 如果 MSnip 帮到了你，欢迎点个 ⭐ Star，让更多人看到它。

## 开发

MSnip 不依赖任何第三方库：算法和数据模型放在 `MSnipCore`（不依赖界面，可单独测试），AppKit 界面放在 `MSnip`。CI 会检查每个源文件不超过 800 行，并运行 700 多项单元测试断言。

```bash
swift build                         # 编译检查
swift run MSnipTests                # 运行单元测试
bash scripts/bundle.sh              # 打包本机架构版本（不到 3 MB）
bash scripts/bundle.sh --arch x86_64 # 打包 Intel 版本（不加参数时打包本机架构）
```

```text
Sources/
├── MSnipCore/      # 几何与吸附探测、标注模型、图像渲染、长图拼接、GIF / MP4 编码、OCR 与翻译配置
├── MSnip/          # 菜单栏、截图界面、贴图、暂存架、拼图、录屏、OCR / 翻译窗口与设置
└── MSnipTests/     # 不依赖外部框架的单元测试
scripts/
├── bundle.sh       # 编译、体积检查与签名打包
├── generate-icon.swift  # 生成应用图标
├── install.sh      # 安装并启动到 /Applications
├── notarize.sh     # 发版用的 Developer ID 签名与 Apple 公证（见 docs/RELEASING.md）
├── setup-cert.sh   # 生成本机固定签名证书
└── update-cask.sh  # 把发布包的版本号与 SHA256 写入 Homebrew Cask
```

<details>
<summary><b>体积与性能</b></summary>

| 项目 | 数值 | 说明 |
| :--- | :--- | :--- |
| Apple 芯片版应用（arm64） | 2.9 MB（Zip 1.4 MB） | 打包脚本限制不超过 3 MB |
| Intel 版应用（x86_64） | 3.7 MB（Zip 1.7 MB） | 打包脚本限制不超过 4 MB |
| 应用图标 | 68 KB | 程序生成的矢量图标 |
| 第三方依赖 | 0 | `Package.swift` 的依赖列表为空 |
| 待机 CPU | 0%（实测） | 纯事件驱动，没有定时轮询；截图、录屏结束后立即释放全屏图像和临时文件 |
| 截图界面刷新 | 跟随屏幕刷新率 | ProMotion 屏幕上可达 120Hz |

</details>

## Star History

<a href="https://www.star-history.com/#xy-tuoren/MSnip&Date">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=xy-tuoren/MSnip&type=Date&theme=dark" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=xy-tuoren/MSnip&type=Date" />
   <img alt="Star History Chart" src="https://api.star-history.com/svg?repos=xy-tuoren/MSnip&type=Date" />
 </picture>
</a>

## 鸣谢

感谢 [LINUX DO](https://linux.do/) 社区各位佬友的反馈、建议与支持，也感谢 macOS 效率工具生态里众多优秀作品带来的启发。

## 许可协议

本项目采用 [PolyForm Noncommercial License 1.0.0](LICENSE)（SPDX：`PolyForm-Noncommercial-1.0.0`），源码公开，但不属于 OSI 定义的开源协议：

- **允许**：个人学习、研究和非商业用途的免费使用，阅读源码、自行编译，以及非商业的修改与分享（分发时须保留原始版权声明和协议文本）。
- **禁止**：未经作者书面授权的任何商业用途，包括直接或打包售卖、闭源或换皮分发、集成到付费软件或商业服务中。
- **商业授权**：企业使用、商业分发或定制合作，请通过 [GitHub Issues](https://github.com/xy-tuoren/MSnip/issues) 联系作者。
