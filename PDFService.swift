import Foundation
import AppKit
import PDFKit

/// The core business logic for PDF operations.
/// This service handles merging, compressing, and splitting PDFs.
/// It does not depend on AppKit UI elements (like windows or alerts).
struct PDFService {
    static let shared = PDFService()
    
    // MARK: - PDF Processing
    
    /// Merges the selected PDFs into a single file at the specified output URL.
    /// Iterates through each document, unlocks it if necessary, and copies its pages into a new merged PDFDocument.
    func mergePDFs(urls: [URL], to outputURL: URL, passwords: [String: String]) throws {
        let merged = PDFDocument()
        var insertionIndex = 0

        for url in urls {
            let document = try openDocument(url, passwords: passwords)
            for pageIndex in 0..<document.pageCount {
                guard let page = document.page(at: pageIndex) else {
                    throw AppError.message("Could not read page \(pageIndex + 1) in \(url.lastPathComponent)")
                }
                merged.insert(page, at: insertionIndex)
                insertionIndex += 1
            }
        }

        guard insertionIndex > 0 else {
            throw AppError.message("No pages found in the selected PDFs.")
        }
        guard merged.write(to: outputURL) else {
            throw AppError.message("Could not write merged PDF.")
        }
    }

    /// Opens a PDF document and attempts to unlock it using the provided passwords.
    func openDocument(_ url: URL, passwords: [String: String]) throws -> PDFDocument {
        guard let document = PDFDocument(url: url) else {
            throw AppError.message("Could not open PDF: \(url.lastPathComponent)")
        }
        if document.isLocked {
            guard let password = passwords[url.path], document.unlock(withPassword: password) else {
                throw AppError.message("Password required or incorrect for: \(url.lastPathComponent)")
            }
        }
        return document
    }

    /// Compresses a single PDF by rasterizing each page to an image and re-embedding it.
    /// - Parameters:
    ///   - inputURL: The URL of the PDF to compress.
    ///   - outputURL: The destination URL for the compressed PDF.
    ///   - level: The desired compression level (High, Medium, Low).
    ///   - passwords: A dictionary of provided passwords for locked documents.
    func compressPDF(_ inputURL: URL, to outputURL: URL, level: CompressionLevel, passwords: [String: String]) throws {
        let document = try openDocument(inputURL, passwords: passwords)
        try renderCompressedPDF(from: document, to: outputURL, level: level)
    }

    /// Compresses and merges multiple PDFs into a single file.
    func compressAndMergePDFs(urls: [URL], to outputURL: URL, level: CompressionLevel, passwords: [String: String]) throws {
        let merged = PDFDocument()
        var insertionIndex = 0
        for url in urls {
            let document = try openDocument(url, passwords: passwords)
            for pageIndex in 0..<document.pageCount {
                guard let page = document.page(at: pageIndex) else {
                    throw AppError.message("Could not read page \(pageIndex + 1) in \(url.lastPathComponent)")
                }
                merged.insert(page, at: insertionIndex)
                insertionIndex += 1
            }
        }
        try renderCompressedPDF(from: merged, to: outputURL, level: level)
    }

    // Compression works by rasterizing each PDF page, JPEG-compressing it,
    // then writing those compressed page images into a new PDF. This is lossy,
    // but it is predictable and fully local.
    private func renderCompressedPDF(from document: PDFDocument, to outputURL: URL, level: CompressionLevel) throws {
        let pdfData = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData) else {
            throw AppError.message("Could not create compressed PDF data.")
        }
        var mediaBox = CGRect.zero
        guard let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            throw AppError.message("Could not create compressed PDF context.")
        }

        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex) else {
                throw AppError.message("Could not read page \(pageIndex + 1).")
            }
            let pageBounds = page.bounds(for: .mediaBox)
            let pixelSize = NSSize(width: pageBounds.width * level.scale, height: pageBounds.height * level.scale)
            let image = NSImage(size: pixelSize)
            image.lockFocus()
            NSColor.white.setFill()
            NSRect(origin: .zero, size: pixelSize).fill()
            if let graphicsContext = NSGraphicsContext.current?.cgContext {
                graphicsContext.saveGState()
                graphicsContext.scaleBy(x: level.scale, y: level.scale)
                graphicsContext.translateBy(x: -pageBounds.minX, y: -pageBounds.minY)
                page.draw(with: .mediaBox, to: graphicsContext)
                graphicsContext.restoreGState()
            }
            image.unlockFocus()

            guard let jpegData = jpegData(from: image, compression: level.jpegQuality),
                  let pageImage = NSImage(data: jpegData) else {
                throw AppError.message("Could not compress page \(pageIndex + 1).")
            }

            var box = pageBounds
            context.beginPDFPage([kCGPDFContextMediaBox as String: NSData(bytes: &box, length: MemoryLayout<CGRect>.size)] as CFDictionary)
            let drawRect = CGRect(x: 0, y: 0, width: pageBounds.width, height: pageBounds.height)
            if let cgImage = pageImage.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                context.draw(cgImage, in: drawRect)
            }
            context.endPDFPage()
        }
        context.closePDF()

        guard pdfData.write(to: outputURL, atomically: true) else {
            throw AppError.message("Could not write compressed PDF.")
        }
    }

    private func jpegData(from image: NSImage, compression: CGFloat) -> Data? {
        guard let tiffData = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData) else {
            return nil
        }
        return bitmap.representation(using: .jpeg, properties: [.compressionFactor: compression])
    }

    /// Splits a single PDF into multiple smaller PDFs based on a provided SplitPlan.
    /// Generates individual PDF files for each page range defined in the plan.
    /// - Parameters:
    ///   - document: The source PDFDocument to split.
    ///   - sourceURL: The URL of the source document (used for naming outputs).
    ///   - plan: The SplitPlan containing the page ranges to extract.
    ///   - outputFolder: The destination folder for the split files.
    func splitPDF(_ document: PDFDocument, sourceURL: URL, plan: SplitPlan, outputFolder: URL) throws {
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        for (index, range) in plan.ranges.enumerated() {
            let output = PDFDocument()
            var insertionIndex = 0
            for pageNumber in range {
                guard let page = document.page(at: pageNumber - 1) else {
                    throw AppError.message("Could not read page \(pageNumber).")
                }
                output.insert(page, at: insertionIndex)
                insertionIndex += 1
            }
            let outputURL = outputFolder.appendingPathComponent("\(baseName) - part \(index + 1) (pages \(range.lowerBound)-\(range.upperBound)).pdf")
            guard output.write(to: outputURL) else {
                throw AppError.message("Could not write split file: \(outputURL.lastPathComponent)")
            }
        }
    }
    
    // Split syntax is intentionally plain text: commas create output files,
    // hyphens create page ranges, and "end" means the final page.
    func parseSplitPlan(_ input: String, pageCount: Int) throws -> SplitPlan {
        let groups = input.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !groups.isEmpty else {
            throw AppError.message("Enter at least one page group.")
        }

        let ranges: [ClosedRange<Int>] = try groups.map { group in
            let parts = group.split(separator: "-", maxSplits: 1).map(String.init)
            let startText = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let endText = parts.count == 2 ? parts[1].trimmingCharacters(in: .whitespacesAndNewlines) : startText
            let start = try pageNumber(startText, pageCount: pageCount)
            let end = try pageNumber(endText, pageCount: pageCount)
            guard start <= end else {
                throw AppError.message("Invalid page range: \(group)")
            }
            return start...end
        }
        return SplitPlan(ranges: ranges)
    }

    private func pageNumber(_ text: String, pageCount: Int) throws -> Int {
        if text.lowercased() == "end" {
            return pageCount
        }
        guard let number = Int(text), number >= 1, number <= pageCount else {
            throw AppError.message("Invalid page number: \(text)")
        }
        return number
    }
}
