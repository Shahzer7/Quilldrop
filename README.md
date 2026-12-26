# Quilldrop

A light, native Mac word processor for writing, editing and printing everyday documents. Quilldrop opens to a blank A4 page and keeps common formatting controls within reach.

![Quilldrop editor displaying a sample field note on an A4 document](docs/editor.png)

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

For a Release build and ZIP archive, run the following in the repository root.

```sh
Scripts/build.sh
open build/Build/Products/Release/Quilldrop.app
```

The [release archive](https://github.com/Shahzer7/Quilldrop/releases) is built for Apple silicon and signed locally. It is not notarized. Building from source is the recommended route on other Macs.

## Performance and verification

Word counting and pagination wait for a 350 ms pause in typing. The document still shows its edited state immediately.

On one Apple silicon Mac, the median synchronous time for 50 change notifications dropped from **717 ms to 0.38 ms** over five runs against the same 12,000-word sample. This measures the change handler only. The deferred work, text insertion, display and end-to-end typing latency are outside the measurement. See [the benchmark](Tests/Benchmark.swift).

```sh
Scripts/run.sh Smoke
Scripts/run.sh Benchmark
Scripts/run.sh Screenshot
```

The smoke tests check 26 PDF layouts, 16 editable file round trips, list formatting, highlighting and tables. The screenshot script renders only the editor with generated sample text. The custom icon font and app icon ship in the project. Their source files are in Scripts. Regenerating the font requires Python, fontTools and Shapely.
