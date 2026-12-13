import Foundation

/// Command-line interface for the PDF Utility.
/// Allows AI or terminal users to invoke PDF processing without launching the UI.
struct CLI {
    static func run(arguments: [String]) {
        guard arguments.count > 1 else {
            printUsage()
            exit(1)
        }
        
        let command = arguments[1]
        
        do {
            switch command {
            case "--merge":
                try handleMerge(arguments: Array(arguments.dropFirst(2)))
            case "--compress":
                try handleCompress(arguments: Array(arguments.dropFirst(2)))
            case "--split":
                try handleSplit(arguments: Array(arguments.dropFirst(2)))
            case "--help", "-h":
                printUsage()
                exit(0)
            default:
                print("Unknown command: \(command)")
                printUsage()
                exit(1)
            }
            print("Operation completed successfully.")
            exit(0)
        } catch {
            print("Error: \(error.localizedDescription)")
            exit(1)
        }
    }
    
    private static func handleMerge(arguments: [String]) throws {
        guard let outIndex = arguments.firstIndex(of: "--out"), outIndex > 0 else {
            throw AppError.message("Usage: --merge file1.pdf file2.pdf ... --out result.pdf")
        }
        
        let inputPaths = Array(arguments[0..<outIndex])
        let outputPath = arguments[outIndex + 1]
        
        let inputURLs = inputPaths.map { URL(fileURLWithPath: $0) }
        let outputURL = URL(fileURLWithPath: outputPath)
        
        print("Merging \(inputURLs.count) files...")
        try PDFService.shared.mergePDFs(urls: inputURLs, to: outputURL, passwords: [:])
    }
    
    private static func handleCompress(arguments: [String]) throws {
        guard arguments.count >= 3, arguments[1] == "--out" else {
            throw AppError.message("Usage: --compress file.pdf --out result.pdf [--level high|medium|low]")
        }
        
        let inputURL = URL(fileURLWithPath: arguments[0])
        let outputURL = URL(fileURLWithPath: arguments[2])
        var level: CompressionLevel = .medium
        
        if let levelIndex = arguments.firstIndex(of: "--level"), levelIndex + 1 < arguments.count {
            let levelStr = arguments[levelIndex + 1].lowercased()
            switch levelStr {
            case "high": level = .high
            case "medium": level = .medium
            case "low": level = .low
            default: throw AppError.message("Invalid level: \(levelStr). Use high, medium, or low.")
            }
        }
        
        print("Compressing \(inputURL.lastPathComponent) (Level: \(level))...")
        try PDFService.shared.compressPDF(inputURL, to: outputURL, level: level, passwords: [:])
    }
    
    private static func handleSplit(arguments: [String]) throws {
        guard let planIndex = arguments.firstIndex(of: "--plan"),
              let outdirIndex = arguments.firstIndex(of: "--outdir"),
              planIndex == 1, outdirIndex == 3, arguments.count >= 5 else {
            throw AppError.message("Usage: --split file.pdf --plan '1-3,4-end' --outdir /path/to/folder")
        }
        
        let inputURL = URL(fileURLWithPath: arguments[0])
        let planStr = arguments[2]
        let outdirURL = URL(fileURLWithPath: arguments[4])
        
        let document = try PDFService.shared.openDocument(inputURL, passwords: [:])
        let plan = try PDFService.shared.parseSplitPlan(planStr, pageCount: document.pageCount)
        
        print("Splitting \(inputURL.lastPathComponent) with plan \(planStr)...")
        try PDFService.shared.splitPDF(document, sourceURL: inputURL, plan: plan, outputFolder: outdirURL)
    }

    private static func printUsage() {
        print("""
        PDF Utility CLI
        
        Usage:
          PDFUtility <command> [options]
          
        Commands:
          --merge <file1.pdf> <file2.pdf> ... --out <result.pdf>
              Merges multiple PDFs into one.
              
          --compress <file.pdf> --out <result.pdf> [--level high|medium|low]
              Compresses a PDF. Default level is medium.
              
          --split <file.pdf> --plan <plan_string> --outdir <folder>
              Splits a PDF. Plan syntax: '1-3,4-5,6-end'.
              
        Examples:
          PDFUtility --merge a.pdf b.pdf --out merged.pdf
          PDFUtility --compress large.pdf --out small.pdf --level high
          PDFUtility --split doc.pdf --plan '1,2-4,5-end' --outdir ./split_pages
        """)
    }
}
