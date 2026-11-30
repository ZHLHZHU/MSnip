<div align="center">

<img src="docs/msnip-icon.png" width="112" alt="MSnip icon">

# MSnip

**A native macOS screenshot tool in under 3 MB**

Capture & annotate · Pin to desktop · Scrolling capture · Shelf & collage · GIF / MP4 recording · OCR · Translation · Math to LaTeX<br/>
All in one menu bar app. Captures stay on your Mac by default; source-available and free for personal use.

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

[**⬇️ Download**](https://github.com/xy-tuoren/MSnip/releases/latest) · [Comparison](#how-it-compares) · [In action](#see-it-in-action) · [Install](#install) · [Features](#features) · [Shortcuts](#keyboard-shortcuts) · [FAQ](#faq) · [简体中文](README.md)

</div>

<br/>

[![Press ⌥A to capture a TypeScript error, mark the failing expression with a box, an arrow and a note, copy it, then press ⌘V in Terminal to paste the screenshot's file path](docs/showcase/hero-en.gif)](docs/showcase/README.md)

<p align="center"><sub>Capture and mark up an error, copy it, and <code>⌘V</code> in a terminal pastes the image path, ready for Claude Code or Codex to read. <a href="docs/showcase/README.md">More workflows</a></sub></p>

## Why MSnip

- To **paste a screenshot into Claude Code or Codex**, copy it and press `⌘V` in a supported terminal, including your IDE’s terminal. The assistant gets a file path it can read. In chat apps and browsers, the same shortcut pastes the image.
- **Small but complete**: the Apple silicon app is under 3 MB, idles at 0% CPU with no background polling, frees memory as soon as a capture ends, and uses only frameworks that ship with macOS. Screenshots, pins, scrolling capture, recording, OCR, translation and math recognition live in one menu bar app.
- **Redact before you share**: MSnip finds API keys / JWTs, emails, phone numbers, national ID numbers, IP addresses and card numbers in the selection, on your Mac, and pixelates them in one click; `⌘Z` undoes it. Add arrows, numbered steps and a spotlight, and a doc or bug report is marked up in one pass.
- **Read foreign text, copy formulas**: capture to extract text or translate in place; tables become Markdown and formulas become LaTeX. Apple's offline OCR and translation work out of the box, and you can plug in OpenAI, Claude, Gemini, DeepSeek and other models, or Baidu, Tencent, Youdao and DeepL.
- **Pins, Shelf and collage**: pin a screenshot on your desktop to compare against, select text in it, or let clicks pass through. Move the pointer to the top edge of the screen to open the Shelf, pick a few items and turn them into a collage or a merged PDF.
- **Scrolling capture and recording**: capture long pages scrolling vertically or horizontally. Record MP4 or GIF with system audio, click and keystroke overlays and live drawing, and trim the start and end of an MP4 before saving it.
- **Source-available, no telemetry**: no account and no analytics. Capturing and recognition run locally by default, and API keys you add can live in the macOS Keychain.

## How it compares

> Compiled from each product's website (late November 2026), at list prices. "—" means the website doesn't mention it or says it isn't supported. If something is wrong, please [open an issue](https://github.com/xy-tuoren/MSnip/issues).

| | macOS built-in | Shottr | Snipaste | CleanShot X | PixPin | **MSnip** |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Price** | Free | Free to use, $12 license | Free for personal use, Pro from $8.99 | $35 one-time (1 year of updates) | Free basic, membership ¥80/year | **Free for personal and noncommercial use** |
| **Platforms** | macOS | macOS | Windows / macOS / Linux | macOS | Windows / macOS | macOS |
| **Source available** | — | — | — | — | — | **✓** |
| **Pin to desktop** | — | ✓ | ✓ | ✓ | ✓ | **✓** |
| **Scrolling capture** | — | ✓ | — | ✓ vertical + horizontal | ✓ | **✓ vertical + horizontal** |
| **Screen recording** | ✓ video | — | — | ✓ video + GIF | ✓ video + GIF | **✓ MP4 + GIF, MP4 trimming** |
| **Text recognition (OCR)** | after opening in Preview | ✓ | ✓ Pro | ✓ | ✓ | **✓ offline, or a cloud service** |
| **Translate a capture** | after opening in Preview | — | — | — | ✓ membership | **✓ offline, or an LLM** |
| **Math to LaTeX** | — | — | — | — | ✓ membership | **✓ with a recognition service you set up** |
| **Detect and redact sensitive info automatically** | — | — | — | — | ✓ | **✓** |
| **Paste as an image path in terminals** | — | — | — | — | — | **✓** |

**Which one fits**

- **Screenshots, markup and the occasional pin**: the macOS built-in tool or Snipaste is enough.
- **Native and tiny, plus scrolling capture and OCR**: Shottr is also small (about 2.5 MB on its website), but its website lists no recording or translation.
- **Cloud sharing and team features**: CleanShot X comes with cloud storage and share links, which MSnip doesn't have.
- **Windows as well as Mac**: Snipaste and PixPin run on both; MSnip is macOS only.
- **MSnip fits** if you want recording, offline OCR and translation, math recognition and automatic redaction in one native app under 3 MB, or if you often paste screenshots into AI assistants in the terminal such as Claude Code or Codex. It's source-available, with no account and no telemetry.

**Size and resources**: MSnip uses only frameworks that ship with macOS, so the Apple silicon app is under 3 MB and idles at 0% CPU. Tools packaged with cross-platform frameworks such as Electron or Qt bundle their own runtime or a browser engine and are usually much larger, and Electron apps keep several background processes running.

MSnip also has the top Shelf, collage and merged PDF, table-to-Markdown, and LLM translation over several protocols with primary/backup failover.

## See it in action

These clips were recorded in MSnip using sample field notes, maps, a color test card, code and configuration files.

[Translate in place](#translate-in-place) · [Math to LaTeX](#math-to-latex) · [One-click redaction](#one-click-redaction) · [Table OCR](#table-ocr) · [Scrolling capture](#scrolling-capture)<br/>
[Find recent screenshots in the menu bar](#find-recent-screenshots-in-the-menu-bar) · [Select items on the Shelf](#top-shelf) · [Image collage](#image-collage) · [Record and trim](#record-and-trim) · [Draw while recording](#draw-while-recording)

### Translate in place

Select a passage and press `Y`. Apple's offline translator puts the translation where each paragraph was, and longer English text expands into the free space beside it. Hold the mouse button to compare with the original.

![Select a Chinese API guide and press Y: the English translation appears in place of each paragraph, and holding the mouse shows the original](docs/showcase/translate-en.gif)

### Math to LaTeX

Select an equation and press `⇧T` to have a vision model turn it into LaTeX. The result window shows the original on the left and a live preview with the source on the right; check it, then copy.

![Select the softmax equation and press ⇧T: the result window shows the original, a rendered preview and the LaTeX source](docs/showcase/latex-en.gif)

### One-click redaction

Select the output of `cat .env` in a terminal and click Redact. The API key, email address and phone number are masked, and the variable names stay readable.

![The API key, email address and phone number in a terminal's .env output are pixelated](docs/showcase/stills/redaction-en.png)

### Table OCR

Press `⌥A` to select the table, then `⌘O` to open the text recognition window. Click **Copy Table** and paste into a note with `⌘V`. The three stations, their elevations and their distances keep their rows and columns in Markdown.

![Selecting the field log, clicking Copy Table and pasting all three columns into a Markdown note](docs/showcase/table-ocr-en.webp)

### Scrolling capture

Press `⌥E`, select the list and scroll down. The preview on the right grows as you scroll. All 18 stations in this field log fit into one image, with the header appearing only once. [View the full 832 × 1688 PNG](docs/showcase/outputs/trail-log.png)

![The Chinese field log scrolls to station 18 as the preview grows, followed by the exported image and close-ups of its first and last rows](docs/showcase/scrolling-capture.webp)

<a name="menu-bar"></a>
<a name="open-the-shelf-from-the-menu-bar"></a>

### Find recent screenshots in the menu bar

Click the **MSnip icon** on the right side of your Mac’s menu bar to find the screenshot, OCR, recording and collage commands. Hover over **Recent Screenshots** to see a thumbnail, capture time and pixel dimensions for each shot. Click an entry to copy that screenshot to the clipboard.

![The pointer clicks the MSnip icon to open the full menu, then rests on Recent Screenshots (3) to reveal three map thumbnails with capture times and dimensions](docs/showcase/menu-bar-en.webp)

### Top Shelf

Rest the pointer at the top edge of the screen to open the Shelf. Hold `⌘` and click Breakwater, Tide pools and Lookout. The 1, 2 and 3 on the cards show the order they’ll appear in the collage.

![The Shelf slides down and the three maps receive numbered badges in the order they are selected](docs/showcase/top-shelf-en.webp)

### Image collage

Click the Shelf’s collage button to see the three maps in a row. Choose **Grid** for a two-column preview, then click **Save** to export the PNG. Choose **PDF Pages** to export a single PDF with one screenshot per page. [View the finished atlas (PNG)](docs/showcase/outputs/coast-atlas-en.png)

![The three coastal maps switch from a horizontal strip to a two-column grid in the collage window before saving](docs/showcase/collage-en.webp)

### Record and trim

Press `⌥R`, drag around the test card and press `↩` to start recording. Click Copper, then Indigo. Click the scissors to open the timeline, drag the blue handles to trim the start and end, then save the MP4.

![MSnip records the card changing from Moss to Copper to Indigo, then trims both ends on the timeline](docs/showcase/record-and-trim-en.webp)

To try it yourself, unzip the test page, open the HTML file in a browser and choose **English**. [Download the offline test page (ZIP)](docs/showcase/recording-test.zip?raw=true) · [Download the trimmed MP4 (8 seconds)](docs/showcase/outputs/swatch-recording-en.mp4?raw=true)

### Draw while recording

Click the pen on the recording toolbar. Hold `⇧` as you draw to keep the stroke on screen. Watch the circle around `#345BC4` in the live recording and again in the exported MP4.

![The recording pen circles the Indigo hex code, then the exported MP4 plays back the same stroke](docs/showcase/recording-ink-en.webp)

### Settings in light mode

<details name="msnip-settings" open>
<summary>Appearance, language and screenshot location</summary>
<p align="center">
  <a id="msnip-settings-general" name="user-content-msnip-settings-general"></a>
  <strong aria-current="true">General</strong> ·
  <a href="#user-content-msnip-settings-shortcuts">Shortcuts</a> ·
  <a href="#user-content-msnip-settings-ocr">OCR&nbsp;&amp;&nbsp;Translate</a> ·
  <a href="#user-content-msnip-settings-services">Services</a>
</p>
<p align="center"><img src="docs/msnip-settings-en.png" width="760" alt="General settings in light mode, showing appearance, language and screenshot location"/></p>
</details>

<details name="msnip-settings">
<summary>Global and in-capture shortcuts</summary>
<p align="center">
  <a id="msnip-settings-shortcuts" name="user-content-msnip-settings-shortcuts"></a>
  <a href="#user-content-msnip-settings-general">General</a> ·
  <strong aria-current="true">Shortcuts</strong> ·
  <a href="#user-content-msnip-settings-ocr">OCR&nbsp;&amp;&nbsp;Translate</a> ·
  <a href="#user-content-msnip-settings-services">Services</a>
</p>
<p align="center"><img src="docs/msnip-settings-shortcuts-en.png" width="760" alt="Shortcuts settings in light mode, showing global and in-capture shortcuts"/></p>
</details>

<details name="msnip-settings">
<summary>Screenshot translation, text recognition and LaTeX</summary>
<p align="center">
  <a id="msnip-settings-ocr" name="user-content-msnip-settings-ocr"></a>
  <a href="#user-content-msnip-settings-general">General</a> ·
  <a href="#user-content-msnip-settings-shortcuts">Shortcuts</a> ·
  <strong aria-current="true">OCR&nbsp;&amp;&nbsp;Translate</strong> ·
  <a href="#user-content-msnip-settings-services">Services</a>
</p>
<p align="center"><img src="docs/msnip-settings-ocr-en.png" width="760" alt="OCR &amp; Translate settings in light mode, showing screenshot translation, text recognition and LaTeX"/></p>
</details>

<details name="msnip-settings">
<summary>Translation services and the active engine</summary>
<p align="center">
  <a id="msnip-settings-services" name="user-content-msnip-settings-services"></a>
  <a href="#user-content-msnip-settings-general">General</a> ·
  <a href="#user-content-msnip-settings-shortcuts">Shortcuts</a> ·
  <a href="#user-content-msnip-settings-ocr">OCR&nbsp;&amp;&nbsp;Translate</a> ·
  <strong aria-current="true">Services</strong>
</p>
<p align="center"><img src="docs/msnip-settings-services-en.png" width="760" alt="Services settings in light mode, showing translation services and the active engine"/></p>
</details>

## Install

### Homebrew (recommended)

```bash
brew tap xy-tuoren/msnip https://github.com/xy-tuoren/MSnip
brew install --cask xy-tuoren/msnip/msnip
```

Upgrade later with `brew upgrade --cask msnip`. Since Homebrew 7, third-party taps are untrusted by default, so the first install uses the full name (which trusts it); if an upgrade complains about an untrusted tap, run `brew trust xy-tuoren/msnip` once.

### Direct download

From [Releases](https://github.com/xy-tuoren/MSnip/releases/latest):

- `MSnip-v*-macOS-arm64.zip`: for Apple silicon (M1 and later), about 1.4 MB
- `MSnip-v*-macOS-x86_64.zip`: for Intel Macs, about 1.7 MB

Not sure which chip you have? Open the Apple menu › About This Mac: a "Chip" line starting with Apple M means Apple silicon, a "Processor" line mentioning Intel means Intel. Homebrew picks the right one automatically.

Unzip and drag it into Applications. The app is not notarized by Apple yet, so if macOS says it is damaged or from an unidentified developer the first time you open it, run once:

```bash
xattr -cr /Applications/MSnip.app
```

Homebrew installs don't need this step.

> [!IMPORTANT]
> The only official sources are GitHub Releases and Homebrew. MSnip is free for personal use; if you paid for it anywhere, ask the seller for a refund.

### Build from source

Requires the Xcode Command Line Tools (`xcode-select --install`):

```bash
git clone https://github.com/xy-tuoren/MSnip.git
cd MSnip
bash scripts/install.sh --rebuild
```

> [!TIP]
> If you rebuild often, run `bash scripts/setup-cert.sh` once to create a persistent local signing certificate, so updates keep your Screen Recording and Accessibility permissions.

### Requirements

- macOS 14 Sonoma or later, on Apple silicon or Intel; Apple offline translation needs macOS 15+. On macOS 12–13, please keep using [v1.0.0](https://github.com/xy-tuoren/MSnip/releases/tag/v1.0.0).
- Permissions: **Screen Recording** (required); **Accessibility** (optional, for control-level snapping, detecting editor terminals and taking over conflicting shortcuts).
- Interface language: English / 简体中文, following your system by default. Change it in Settings › General › Language.

## 30-second tour

MSnip lives in the menu bar and stays out of the Dock.

1. **Capture and paste into your AI tool**: press `⌥A`. As you move the cursor MSnip snaps to windows, cards and buttons (scroll or `[` `]` to change level). Click to lock the region and double-click to copy. `⌘V` in a terminal or Claude Code pastes a path; `⌘V` in Slack or a document pastes the image.
2. **Redact, then share**: after selecting, click the privacy button on the toolbar and sensitive text is covered automatically. Press `⌘Z` if it covered too much.
3. **Pin it for reference**: press `P` after capturing to pin it to the desktop. Push the cursor to the top edge of the screen to open the Shelf, `⌘-click` a few items, and build a collage or a merged PDF.
4. **Record and trim**: press `⌥R`, select an area and start recording; you can draw while you record. When an MP4 is done, click the scissors and drag the ends to trim.

## Features

### Capture and selection

- **Smart snapping**: detects the Dock, menu bar, windows, buttons and other controls, plus visually closed card regions, and ignores the invisible wrapper layers in web and Electron apps. The highlight stays on a button as you move across it. When you cross a gap between controls, it switches directly to the next confirmed target. A click selects at the pointer. Scroll or press `[` `]` to move between control, region, window and full screen; press `F` to align to the window underneath.
- **Delayed capture** (`⌥W`, 1–60 s): a countdown ring for capturing context menus and hover states. Click the ring to capture now, `Esc` to cancel.
- **Capture current screen** (`⌥S`): captures the display under the cursor; the default action can copy, save or both.
- **Single window** (`⇧↩`): drops the background and exports the window with its native transparent macOS shadow.
- **Rounded corners and glow** (`B` / `G`): two knobs at the top-right of the selection adjust corner radius and outer glow by dragging or scrolling.
- **Export**: PNG / JPG / HEIC / AVIF / BMP / TIFF, optional 1× saving on Retina displays, and file name templates such as `MSnip-{date}-{time}-{w}x{h}`. Saving, finishing a recording or a one-key full-screen capture shows a clickable preview card in the bottom-right corner, while a plain copy stays quiet by default; Settings › General can show it every time or turn it off.

### Annotation and redaction

- **12 tools**: rectangle, ellipse, arrow, line, pen, highlighter, numbered steps `①②③`, mosaic, Gaussian blur, spotlight, text and eraser.
- **Privacy redaction**: finds API keys / JWTs, emails, phone numbers, 18-digit Chinese ID numbers, IPv4 addresses and bank card numbers on your Mac and covers them. `⌘Z` undoes it in one step.
- **Editing**: select any annotation to adjust its handles; `⌘C` / `⌘V` copy and paste, `⌘D` duplicates in place (step numbers keep counting), with up to 100 levels of undo / redo.

### Pins, Shelf and Collage

- **Pin to desktop**: adjustable glowing border, resize from any edge or corner, select text right on the image (Live Text), `⌘-drag` the image out as a file into a chat or Finder, `P` for click-through, and pins snap to each other as you drag.
- **Top Shelf**: rest the cursor at the top edge of the screen to open it, or drag a file there to pop it open right away; it can also be toggled with a shortcut or kept visible. It holds recent screenshots, recordings, files and text, and supports click to copy, re-annotating, ordered `⌘-click` multi-select and dragging items out.
- **Collage and PDF**: arrange several images and combine them into one (horizontal, vertical or a 2–4 column grid, with aspect presets, spacing, corner radius, shadow, background and watermark, plus annotating right on the canvas), or merge them into a multi-page PDF.

### Scrolling capture and recording

- **Scrolling capture** (`⌥E`, or `L` while capturing): scrolls down or to the right, removes fixed headers, footers and sidebars, `⌘Z` drops the last segment, and recovers automatically when frames fall out of step.
- **Recording** (`⌥R`, or `V` while capturing):
  - MP4 uses hardware H.264 at Standard / HD / Original (Retina 1:1) quality, at 30 / 60 fps or your display's refresh rate;
  - records system audio, shows click ripples and keystrokes, and lets you draw with a red pen or laser pointer while recording;
  - trim an MP4's start and end losslessly in the trim window, with Space to play;
  - GIF comes in Light / Standard / HD and streams to disk while recording, so long clips don't fill your memory.

### OCR, translation and math (`⌥F` / `⌥D`)

- **Translation**: in-place translation by paragraph, or a side-by-side window that streams results. Apple's offline translation on macOS 15+; LLMs over the OpenAI Chat / Responses, Anthropic Messages and Gemini protocols, including DeepSeek, Zhipu, Qwen, Doubao, Kimi, Ollama and custom relays, with primary / fallback switching; plus Tencent, Baidu, Youdao and DeepL.
- **OCR**: select text in place, compare side by side, or copy silently. Besides Apple's offline engine it supports vision LLMs, Baidu, Tencent, Youdao and custom HTTP endpoints (compatible with Umi-OCR, PaddleOCR and RapidOCR). Tables export to Markdown / TSV, and QR codes and barcodes are recognized too.
- **Math**: vision LLMs, SimpleTex, Mathpix or basic offline recognition (simple inline symbols only; use one of the others for fractions, sub- and superscripts or Greek letters), previewed instantly with MathML and typeset with KaTeX when online.

### Automation

Works with Raycast, Alfred, Shortcuts and shell scripts:

```bash
open "msnip://capture"     # also translate, ocr, silent-ocr, shelf, long, record, pin, settings
```

A running MSnip can also be triggered with `MSnip --enter=ocr|shelf|long|video|pin`. For safety, an externally triggered full-screen capture never happens silently: MSnip opens the capture overlay for you to confirm, so other programs can't borrow its Screen Recording permission.

## Keyboard shortcuts

### Global shortcuts

Four built-in presets, or record your own. Settings can scan for shortcuts that clash with other apps and let MSnip take them over.

| Action | Left-hand (default) | Number keys | F-keys | Classic |
| :--- | :---: | :---: | :---: | :---: |
| **Capture area** | `⌥A` | `⌃1` | `F1` | `⌃⌘A` |
| **Pin to desktop** | `⌥T` | `⌃2` | `F2` | `⌃⌘T` |
| **Capture current screen** | `⌥S` | `⌃3` | `F3` | `⌃⌘S` |
| **Translate screenshot** | `⌥D` | `⌃4` | `F4` | `⌃⌘D` |
| **Scrolling capture** | `⌥E` | `⌃5` | `F5` | `⌃⌘E` |
| **Record area (GIF / MP4)** | `⌥R` | `⌃6` | `F6` | `⌃⌘R` |
| **Delayed capture** | `⌥W` | `⌃7` | `F7` | `⌃⌘W` |
| **Extract text (OCR)** | `⌥F` | `⌃8` | `F8` | `⌃⌘G` |
| **Top Shelf** | `⌥Q` | `⌃9` | `F9` | `⌃⌘K` |
| Math recognition / show-hide pins / recapture last region | Assignable | Assignable | Assignable | Assignable |

<details>
<summary><b>Shortcuts inside the capture overlay and pins</b></summary>

#### Capture overlay (every single key can be changed in Settings)

| Key / gesture | Action |
| :--- | :--- |
| Move / scroll / `[` `]` | Smart snapping; move between control, region, window and full screen |
| `Enter` / `C` / double-click | Copy to the clipboard and finish (`⇧⌘C` / `⌥↩` always attach a temporary file path) |
| `S` / `⌘S` (add `⇧` for Save As) | Save to the default folder / open Save As |
| `P` | Pin to desktop |
| `F` / `⇧↩` (add `⌥` for single window) | Align to the window underneath / capture a single window with shadow |
| `B` / `G` (or scroll the top-right knobs) | Corner radius / outer glow (add `⌥` to reset) |
| `1`–`9` / `R` `A` `D` `W` `N` `M` `E` | Rectangle / ellipse, arrow, pen / highlighter, text, steps, mosaic / blur, spotlight, eraser |
| `T` / `⇧T` / `Y` | Extract text in place / math recognition / translate in place (add `⌥` for the side-by-side window) |
| `L` / `V` | Scrolling capture / record area |
| `Z` / `X` / `I` / `Tab` | Pixel ruler / copy coordinates / color picker / switch color format |

#### Pins

| Key / gesture | Action |
| :--- | :--- |
| Drag any corner or edge | Resize proportionally |
| Scroll / `⌘ + scroll` / `⌥ + scroll` | Zoom / opacity / glow strength |
| Select text / drag empty space / `⌥ + drag` | Select text in the image; dragging snaps to other pins (hold `⌥` to turn snapping off) |
| `⌘ + drag` | Drag the image out as a `.png` file into a chat, browser or Finder |
| `⌘S` / `⇧⌘S` / `↓` on the floating bar | Save to the default folder / Save As |
| `E` / `C` / `R` / `H` / `P` | Annotate / crop / rotate 90° clockwise / flip horizontally / click-through |
| `T` / `Y` / `Esc` or double-click empty space | Extract text / translate / close the pin |

</details>

## FAQ

<details>
<summary><strong>macOS says the app is damaged or from an unidentified developer</strong></summary>

The app is not notarized by Apple yet, so macOS quarantines files downloaded in a browser. Run `xattr -cr /Applications/MSnip.app` once and it opens normally. Homebrew installs and builds from source don't hit this.

</details>

<details>
<summary><strong>Do I need to grant Screen Recording and Accessibility again after updating?</strong></summary>

Everyday use and restarts keep your permissions. If you rebuild from source often, run `bash scripts/setup-cert.sh` once to create a persistent local certificate; after that, `bash scripts/install.sh --rebuild` updates never need re-granting.

</details>

<details>
<summary><strong>Does it go online, upload screenshots or collect data?</strong></summary>

It never uploads screenshots or collects data. MSnip has no account and no analytics. Capturing, annotating, redacting, Apple offline OCR, QR scanning, scrolling capture, recording and Apple offline translation all run on your Mac. It only makes network requests in three cases:

- when you configure a cloud translation, OCR or math service in Settings › Services and use it, requests go straight to the endpoint you entered;
- when you open the math result window, it downloads a pinned, integrity-checked KaTeX script from jsDelivr to typeset formulas, without uploading anything; offline, it falls back to built-in MathML;
- to check for updates: at most once a day it reads the latest public version number from GitHub, sending nothing but the MSnip version. When a new version is out, "Update to …" appears at the top of the menu. Click the version number at the top left of Settings to check any time, or turn off "Check for updates automatically" in Settings › General.

To help with troubleshooting, MSnip keeps a local event and error-code log in `~/Library/Logs/MSnip` (no screenshots, recognized or translated text, keys or endpoints; about 1 MB at most). It only leaves your Mac if you click Copy Diagnostics in Settings › General.

</details>

<details>
<summary><strong>I already use Snipaste / PixPin / another screenshot tool. Will they conflict?</strong></summary>

They may want the same shortcuts. Settings › Shortcuts can scan for conflicts and let MSnip take priority, or you can switch to another preset or record your own.

</details>

<details>
<summary><strong>How is it under 3 MB?</strong></summary>

Many screenshot tools ship an Electron or Qt runtime, a browser engine or `ffmpeg`. MSnip uses only frameworks that come with macOS (AppKit, ScreenCaptureKit, Vision, VideoToolbox, Accelerate, Translation), is compiled for size with unused symbols stripped, and draws its 68 KB icon in code. The packaging script refuses to produce a build over the size limit.

</details>

<details>
<summary><strong>Can I use it commercially? Why not MIT?</strong></summary>

MSnip uses the PolyForm Noncommercial 1.0.0 license: the source is available, and personal, research and noncommercial use is free, but selling it, redistributing it under another name or bundling it into paid products is not allowed. For a commercial license, please [open an issue](https://github.com/xy-tuoren/MSnip/issues).

</details>

## Feedback

- Found a bug or have an idea? Please [open an issue](https://github.com/xy-tuoren/MSnip/issues). Including the output of Settings › General › Copy Diagnostics helps a lot.
- If MSnip helps you, a ⭐ star helps other people find it.

## Development

MSnip has no third-party dependencies. Algorithms and models live in `MSnipCore` (no UI, testable on its own) and the AppKit interface lives in `MSnip`. CI checks that no source file exceeds 800 lines and runs 700+ unit test assertions.

```bash
swift build                         # compile check
swift run MSnipTests                # run the unit tests
bash scripts/bundle.sh              # package for this Mac's architecture (under 3 MB)
bash scripts/bundle.sh --arch x86_64 # package the Intel build (no flag: this Mac's architecture)
```

```text
Sources/
├── MSnipCore/      # geometry and snapping, annotation models, rendering, scroll stitching, GIF / MP4 encoding, OCR and translation config
├── MSnip/          # menu bar, capture overlay, pins, Shelf, collage, recording, OCR / translation windows and settings
└── MSnipTests/     # unit tests with no external framework
scripts/
├── bundle.sh       # build, size checks, signing and packaging
├── generate-icon.swift  # generates the app icon
├── install.sh      # installs and launches into /Applications
├── notarize.sh     # Developer ID signing and Apple notarization for releases (see docs/RELEASING.md)
├── setup-cert.sh   # creates a persistent local signing certificate
└── update-cask.sh  # writes the release version and SHA256 into the Homebrew Cask
```

<details>
<summary><b>Size and performance</b></summary>

| Item | Value | Notes |
| :--- | :--- | :--- |
| Apple silicon app (arm64) | 2.9 MB (1.4 MB zipped) | the packaging script caps it at 3 MB |
| Intel app (x86_64) | 3.7 MB (1.7 MB zipped) | the packaging script caps it at 4 MB |
| App icon | 68 KB | vector icon drawn in code |
| Third-party dependencies | 0 | `Package.swift` lists none |
| Idle CPU | 0% (measured) | fully event-driven, no polling timers; full-screen images and temporary files are released as soon as a capture or recording ends |
| Capture overlay refresh | follows the display | up to 120 Hz on ProMotion displays |

</details>

## Star History

<a href="https://www.star-history.com/#xy-tuoren/MSnip&Date">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=xy-tuoren/MSnip&type=Date&theme=dark" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=xy-tuoren/MSnip&type=Date" />
   <img alt="Star History Chart" src="https://api.star-history.com/svg?repos=xy-tuoren/MSnip&type=Date" />
 </picture>
</a>

## Acknowledgments

Thanks to the [LINUX DO](https://linux.do/) community for feedback, suggestions and support, and to the many great native macOS utilities that inspired this project.

## License

MSnip is released under the [PolyForm Noncommercial License 1.0.0](LICENSE) (SPDX: `PolyForm-Noncommercial-1.0.0`). The source is available, but this is not an OSI-approved open source license:

- **Allowed**: free personal, research and noncommercial use, reading the source, building it yourself, and noncommercial modification and sharing (keep the original copyright notice and license text when redistributing).
- **Not allowed**: any commercial use without the author's written permission, including selling it directly or in a bundle, closed-source or rebranded redistribution, or integrating it into paid software or services.
- **Commercial licensing**: for business use, commercial redistribution or custom work, contact the author through [GitHub Issues](https://github.com/xy-tuoren/MSnip/issues).
