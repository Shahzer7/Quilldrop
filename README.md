<p align="center"><img src="docs/icon.png" width="100" alt="Quilldrop feather and ink drop"></p>
<h1 align="center">Quilldrop for Mac</h1>
<p align="center">Write on a clean page, edit a Word document or print a letter at the right size.</p>
<p align="center">
  <a href="https://github.com/Shahzer7/Quilldrop/releases/latest/download/Quilldrop.dmg"><strong>Download for Mac (.dmg)</strong></a> ·
  <a href="#install">Install</a> ·
  <a href="#print-on-a4-or-legal">Printing guide</a>
</p>
<p align="center">
  <a href="https://github.com/Shahzer7/Quilldrop/actions/workflows/mac.yml"><img alt="Build and test" src="https://github.com/Shahzer7/Quilldrop/actions/workflows/mac.yml/badge.svg"></a>
  <img alt="Requires macOS 14 or later" src="https://img.shields.io/badge/macOS-14%2B-355679">
</p>

![Quilldrop showing a formatted field note with the paper selector set to A4](docs/editor.png)

Quilldrop is a native Swift and AppKit word processor by [Hasan Nawaz Shahzer](https://github.com/Shahzer7). Start typing on a blank page or open a DOCX as an editable copy. Your original stays intact. Save locally, share a PDF or check page breaks before printing.

## Install

**macOS 14 Sonoma or later · Apple silicon and Intel**. You don’t need Xcode or a GitHub account.

1. [Download Quilldrop.dmg](https://github.com/Shahzer7/Quilldrop/releases/latest/download/Quilldrop.dmg) and double-click it.
2. Drag **Quilldrop** into **Applications**. Quit any older version first.
3. Eject the disk image and open Quilldrop from Applications.

**First launch** — This build is locally signed and has not been notarized by Apple. If macOS blocks it because it cannot verify the developer, see [Apple’s guide](https://support.apple.com/en-us/102445). Only if you trust the download, open **System Settings → Privacy & Security** after trying to launch it and choose **Open Anyway**. Stop if the alert mentions malware or file damage. On managed Macs, contact your administrator if approval is unavailable.

[Release notes, ZIP and checksums](https://github.com/Shahzer7/Quilldrop/releases/latest) · [Build from source](#build-and-run)

## Print on A4 or Legal

1. Choose **A4** (210 × 297 mm) or **Legal** (8.5 × 14 inches) in the toolbar. The other choices include A2, A3, A5, A6, B4, B5, Letter, Tabloid, Executive, Folio and Statement.
2. Open **File → Page Setup** for landscape orientation, margins or a new default.
3. Choose **File → Print Preview** (⇧⌘P) to inspect page breaks. Use **Print** (⌘P) and confirm the paper size and tray in the macOS print panel.

The editor uses a continuous page at the chosen writing width. Print Preview shows the individual sheets. Paper availability depends on the printer and driver.

## Write and edit

- Style headings, change fonts, highlight text, adjust spacing, align paragraphs and create lists.
- Use **Format → Copy Formatting** (⌥⌘C) and **Paste Formatting** (⌥⌘V) to reuse character styles.
- Open templates and recent files with ⇧⌘N. Find text with ⌘F, or use **Edit → Find and Replace**.
- Toggle full screen with ⌃⌘F, hide the toolbar with ⇧⌘F, and fit the page width with ⌘0.
- Save locally with ⌘S. Quilldrop autosaves named documents and keeps recovery drafts in the Mac user’s Application Support folder.
- Export PDF with ⇧⌘E or send a PDF copy through the macOS share picker.

## File support

| Format | Behavior |
| --- | --- |
| DOCX | Opens an editable copy to protect the original. Basic formatting and paper dimensions are supported. Complex Word features may change. |
| RTF | Editable rich text with local autosave. |
| RTFD | Rich text package for images and tables. |
| PDF | Export, preview, print and share. |

Quilldrop uses one paper size and uniform margins per document. Review imported layouts before printing. The interface stays light independently of macOS appearance.

## Build and run

Requires macOS 14 or later and Xcode. Open **Quilldrop.xcodeproj**, select **Quilldrop** and press ⌘R. The app uses Swift, AppKit, TextKit and PDFKit with no external runtime dependencies.

For a universal Release build, disk image and ZIP archive, run the following in the repository root.

```sh
Scripts/build.sh
open build/Build/Products/Release/Quilldrop.app
```

Release maintainers can set `DEVELOPER_ID_APPLICATION` to their Developer ID Application identity and `NOTARY_PROFILE` to a configured notarytool keychain profile before running the build script. The script then signs and notarizes the app and disk image.

## Performance and verification

Word counting and pagination wait for a 350 ms pause in typing. The document still shows its edited state immediately.

On one Apple silicon Mac, the median synchronous time for 50 change notifications dropped from **717 ms to 0.38 ms** over five runs against the same 12,000-word sample. This measures the change handler only. The deferred work, text insertion, display and end-to-end typing latency are outside the measurement. See [the benchmark](Tests/Benchmark.swift).

```sh
Scripts/run.sh Smoke
Scripts/run.sh Benchmark
Scripts/run.sh Screenshot
```

The smoke tests check 26 PDF layouts, 16 editable file round trips, list formatting, highlighting and tables. The screenshot script captures the editor window with sample text and adds a blue backdrop. The custom icon font and app icon ship in the project. Their source files are in Scripts. Regenerating the font requires Python, fontTools and Shapely.
