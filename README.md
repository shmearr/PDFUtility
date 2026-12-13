# PDF Utility

A local macOS app (and CLI) for PDF actions. It runs entirely on your Mac using native AppKit and PDFKit.

## Requirements

- macOS 10.15+
- Xcode Command Line Tools (Swift with AppKit and PDFKit)

## Build & Run

From this folder:

```sh
./build_app.sh
```

This compiles the Swift sources into `PDF Utility.app`, which you can double-click in Finder to launch.

## CLI Usage

The compiled binary (`PDF Utility.app/Contents/MacOS/PDFUtility`) also supports headless CLI commands:

```sh
# Merge PDFs
"./PDF Utility.app/Contents/MacOS/PDFUtility" --merge a.pdf b.pdf --out merged.pdf

# Compress a PDF (levels: high, medium, low)
"./PDF Utility.app/Contents/MacOS/PDFUtility" --compress large.pdf --out small.pdf --level high

# Split a PDF
"./PDF Utility.app/Contents/MacOS/PDFUtility" --split doc.pdf --plan '1,2-4,5-end' --outdir ./split_pages
```

## GUI Features

### Select And Order PDFs

1. Click `Add PDFs` or select PDF files in Finder and click `Add Finder Selection`.
2. New PDFs are appended to the existing selection.
3. Use `Move Up`, `Move Down`, or a row's red `x` button to adjust the list.
4. `Clear` is the only action that removes every selected PDF at once.
5. Use the blue action buttons along the bottom for `Compress`, `Compress + Merge`, `Split`, and `Merge`.

The merge/compress order is the visible order in the selected-file table.

### Merge

1. Select at least two PDFs.
2. Click `Merge`.
3. Enter passwords for protected PDFs when prompted.
4. Pick where to save the merged PDF.

### Compress

1. Select one or more PDFs.
2. Click `Compress`.
3. Choose `High`, `Medium`, or `Low` compression from the estimate dialog.
4. Pick an output location for each compressed file.

Suggested output names use `[FILENAME] - compressed.pdf`.

### Compress + Merge

1. Select at least two PDFs.
2. Click `Compress + Merge`.
3. Choose the compression level.
4. Pick where to save the single compressed merged PDF.

### Split

1. Select exactly one PDF.
2. Click `Split`.
3. Enter page groups such as `1`, `1-3`, or `1-3,4-6,7-end`.
4. Choose a folder for the split output PDFs.

Each comma-separated page group becomes one output PDF.

## Notes

- Password-protected PDFs are checked before merge, compression, and split operations.
- Compression estimates are approximate. Actual output size depends on the PDF contents.
- The first time Finder selection is used, macOS may ask for Automation permission.

## Project Layout

- `main.swift` - entry point routing between CLI and GUI modes.
- `AppDelegate.swift` - native AppKit UI, Finder selection, and action flows.
- `PDFService.swift` - PDFKit merge, compression, split, and password handling.
- `CLI.swift` - command-line interface (`--merge`, `--compress`, `--split`).
- `Models.swift` - shared types and error definitions.
- `build_app.sh` - compiles the Swift sources into `PDF Utility.app`.
