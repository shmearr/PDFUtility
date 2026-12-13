import AppKit
import Foundation
import PDFKit
import UniformTypeIdentifiers

/// The primary delegate managing the application lifecycle and UI.
/// Also acts as the data source and delegate for the files table view.
final class AppDelegate: NSObject, NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate {
    private var window: NSWindow!
    private var filesTitleLabel: NSTextField!
    private var filesTableView: NSTableView!
    private var activityLabel: NSTextField!
    private var selectedFiles: [URL] = []

    // MARK: - App Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildWindow()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    // MARK: - UI Setup

    private func buildWindow() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "PDF Utility"
        window.center()
        window.minSize = NSSize(width: 760, height: 520)

        let root = NSStackView()
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 14
        root.edgeInsets = NSEdgeInsets(top: 22, left: 24, bottom: 22, right: 24)
        root.translatesAutoresizingMaskIntoConstraints = false

        let title = label("PDF Utility", size: 26, weight: .bold)
        let subtitle = label("Select PDFs, arrange their order, then merge, compress, or split them locally.", size: 14)
        subtitle.textColor = .secondaryLabelColor

        let buttonRow = NSStackView()
        buttonRow.orientation = .horizontal
        buttonRow.spacing = 8
        buttonRow.translatesAutoresizingMaskIntoConstraints = false

        let chooseButton = NSButton(title: "Add PDFs", target: self, action: #selector(choosePDFs))
        let finderButton = NSButton(title: "Add Finder Selection", target: self, action: #selector(useFinderSelection))
        let moveUpButton = NSButton(title: "Move Up", target: self, action: #selector(moveSelectedFileUp))
        let moveDownButton = NSButton(title: "Move Down", target: self, action: #selector(moveSelectedFileDown))
        let clearButton = NSButton(title: "Clear", target: self, action: #selector(clearFiles))
        let topSpacer = NSView()

        let actionRow = NSStackView()
        actionRow.orientation = .horizontal
        actionRow.spacing = 10
        actionRow.translatesAutoresizingMaskIntoConstraints = false

        let actionSpacer = NSView()
        let compressButton = primaryActionButton(title: "Compress", action: #selector(compressSelectedPDFs))
        let compressMergeButton = primaryActionButton(title: "Compress + Merge", action: #selector(compressAndMergeSelectedPDFs))
        let splitButton = primaryActionButton(title: "Split", action: #selector(splitSelectedPDF))
        let mergeButton = primaryActionButton(title: "Merge", action: #selector(mergeSelectedPDFs))
        mergeButton.keyEquivalent = "\r"

        for button in [chooseButton, finderButton, moveUpButton, moveDownButton, clearButton] {
            button.controlSize = .large
        }

        buttonRow.addArrangedSubview(chooseButton)
        buttonRow.addArrangedSubview(finderButton)
        buttonRow.addArrangedSubview(moveUpButton)
        buttonRow.addArrangedSubview(moveDownButton)
        buttonRow.addArrangedSubview(clearButton)
        buttonRow.addArrangedSubview(topSpacer)
        topSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        actionRow.addArrangedSubview(actionSpacer)
        actionRow.addArrangedSubview(compressButton)
        actionRow.addArrangedSubview(compressMergeButton)
        actionRow.addArrangedSubview(splitButton)
        actionRow.addArrangedSubview(mergeButton)
        actionSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        filesTitleLabel = label("Selected PDFs - No PDFs chosen yet", size: 15, weight: .semibold)

        filesTableView = NSTableView()
        filesTableView.dataSource = self
        filesTableView.delegate = self
        filesTableView.usesAlternatingRowBackgroundColors = true
        filesTableView.allowsMultipleSelection = false
        filesTableView.headerView = nil
        filesTableView.rowHeight = 46

        let removeColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("remove"))
        removeColumn.width = 44
        filesTableView.addTableColumn(removeColumn)

        let orderColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("order"))
        orderColumn.width = 44
        filesTableView.addTableColumn(orderColumn)

        let fileColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("file"))
        fileColumn.resizingMask = .autoresizingMask
        filesTableView.addTableColumn(fileColumn)

        let filesScroll = NSScrollView()
        filesScroll.hasVerticalScroller = true
        filesScroll.hasHorizontalScroller = true
        filesScroll.borderType = .bezelBorder
        filesScroll.documentView = filesTableView
        filesScroll.translatesAutoresizingMaskIntoConstraints = false
        filesScroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 260).isActive = true

        activityLabel = label("Ready. Add PDFs, then choose an action along the bottom.", size: 13)
        activityLabel.textColor = .secondaryLabelColor
        activityLabel.lineBreakMode = .byWordWrapping
        activityLabel.maximumNumberOfLines = 3

        root.addArrangedSubview(title)
        root.addArrangedSubview(subtitle)
        root.addArrangedSubview(buttonRow)
        root.addArrangedSubview(filesTitleLabel)
        root.addArrangedSubview(filesScroll)
        root.addArrangedSubview(activityLabel)
        root.addArrangedSubview(actionRow)

        let content = window.contentView!
        content.addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            root.topAnchor.constraint(equalTo: content.topAnchor),
            root.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            buttonRow.widthAnchor.constraint(equalTo: root.widthAnchor, constant: -48),
            filesScroll.widthAnchor.constraint(equalTo: root.widthAnchor, constant: -48),
            actionRow.widthAnchor.constraint(equalTo: root.widthAnchor, constant: -48)
        ])

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - File Selection

    @objc private func choosePDFs() {
        let panel = NSOpenPanel()
        panel.title = "Choose PDF files to merge"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.pdf]

        if panel.runModal() == .OK {
            addFiles(panel.urls)
            showInfo(title: "PDFs Added", message: "\(selectedFiles.count) PDF file(s) selected.")
        }
    }

    @objc private func useFinderSelection() {
        do {
            let urls = try finderSelection().filter { $0.pathExtension.lowercased() == "pdf" }
            addFiles(urls)
            if urls.isEmpty {
                showInfo(title: "Finder Selection", message: "No PDFs were selected in Finder.")
            }
        } catch {
            showError(title: "Finder Selection Failed", message: error.localizedDescription)
        }
    }

    @objc private func clearFiles() {
        setFiles([])
    }

    @objc private func removeFile(_ sender: NSButton) {
        let row = sender.tag
        guard selectedFiles.indices.contains(row) else {
            return
        }
        selectedFiles.remove(at: row)
        refreshSelectedFiles()
    }

    @objc private func moveSelectedFileUp() {
        let row = filesTableView.selectedRow
        guard selectedFiles.indices.contains(row), row > 0 else {
            return
        }
        selectedFiles.swapAt(row, row - 1)
        refreshSelectedFiles(selecting: row - 1)
    }

    @objc private func moveSelectedFileDown() {
        let row = filesTableView.selectedRow
        guard selectedFiles.indices.contains(row), row < selectedFiles.count - 1 else {
            return
        }
        selectedFiles.swapAt(row, row + 1)
        refreshSelectedFiles(selecting: row + 1)
    }

    // MARK: - PDF Actions

    @objc private func mergeSelectedPDFs() {
        if selectedFiles.count < 2 {
            showInfo(title: "More PDFs Needed", message: "Choose at least two PDF files to merge.")
            return
        }

        do {
            setActivity("Checking PDFs for password protection...")
            let passwords = try collectPasswords()
            guard let outputURL = chooseOutputURL(suggestedName: "merged.pdf", title: "Save merged PDF as") else {
                setActivity("Merge cancelled.")
                return
            }
            setActivity("Merging PDFs...")
            try PDFService.shared.mergePDFs(urls: selectedFiles, to: outputURL, passwords: passwords)
            setActivity("Merged PDF saved to: \(outputURL.path)")
            showInfo(title: "Merge Complete", message: "Merged PDF saved to:\n\(outputURL.path)")
            NSWorkspace.shared.activateFileViewerSelecting([outputURL])
        } catch {
            showError(title: "Merge Failed", message: error.localizedDescription)
            setActivity("Merge failed: \(error.localizedDescription)")
        }
    }

    @objc private func compressSelectedPDFs() {
        guard !selectedFiles.isEmpty else {
            showInfo(title: "No PDFs Selected", message: "Choose at least one PDF to compress.")
            return
        }

        do {
            setActivity("Checking PDFs for password protection...")
            let passwords = try collectPasswords()
            guard let level = chooseCompressionLevel(for: selectedFiles) else {
                setActivity("Compression cancelled.")
                return
            }

            var savedURLs: [URL] = []
            for url in selectedFiles {
                guard let outputURL = chooseCompressedOutputURL(for: url) else {
                    setActivity("Skipped \(url.lastPathComponent).")
                    continue
                }
                setActivity("Compressing \(url.lastPathComponent)...")
                try PDFService.shared.compressPDF(url, to: outputURL, level: level, passwords: passwords)
                savedURLs.append(outputURL)
            }

            setActivity("Compression complete.")
            showInfo(title: "Compression Complete", message: "Compressed \(savedURLs.count) PDF file(s).")
            if let first = savedURLs.first {
                NSWorkspace.shared.activateFileViewerSelecting([first])
            }
        } catch {
            showError(title: "Compression Failed", message: error.localizedDescription)
            setActivity("Compression failed: \(error.localizedDescription)")
        }
    }

    @objc private func compressAndMergeSelectedPDFs() {
        guard selectedFiles.count >= 2 else {
            showInfo(title: "More PDFs Needed", message: "Choose at least two PDF files to compress and merge.")
            return
        }

        do {
            setActivity("Checking PDFs for password protection...")
            let passwords = try collectPasswords()
            guard let level = chooseCompressionLevel(for: selectedFiles) else {
                setActivity("Compress + merge cancelled.")
                return
            }
            guard let outputURL = chooseOutputURL(suggestedName: "merged - compressed.pdf", title: "Save compressed merged PDF as") else {
                setActivity("Compress + merge cancelled.")
                return
            }

            setActivity("Compressing and merging PDFs...")
            try PDFService.shared.compressAndMergePDFs(urls: selectedFiles, to: outputURL, level: level, passwords: passwords)
            setActivity("Compressed merged PDF saved to: \(outputURL.path)")
            showInfo(title: "Compress + Merge Complete", message: "Saved to:\n\(outputURL.path)")
            NSWorkspace.shared.activateFileViewerSelecting([outputURL])
        } catch {
            showError(title: "Compress + Merge Failed", message: error.localizedDescription)
            setActivity("Compress + merge failed: \(error.localizedDescription)")
        }
    }

    @objc private func splitSelectedPDF() {
        guard selectedFiles.count == 1 else {
            showInfo(title: "Select One PDF", message: "Split works with exactly one selected PDF.")
            return
        }

        do {
            setActivity("Checking PDF...")
            let passwords = try collectPasswords()
            let inputURL = selectedFiles[0]
            let document = try PDFService.shared.openDocument(inputURL, passwords: passwords)
            guard let plan = try showSplitPlanner(for: inputURL, pageCount: document.pageCount) else {
                setActivity("Split cancelled.")
                return
            }
            guard let outputFolder = chooseSplitOutputFolder() else {
                setActivity("Split cancelled.")
                return
            }

            setActivity("Splitting \(inputURL.lastPathComponent)...")
            try PDFService.shared.splitPDF(document, sourceURL: inputURL, plan: plan, outputFolder: outputFolder)
            setActivity("Split complete: \(outputFolder.path)")
            showInfo(title: "Split Complete", message: "Split PDFs saved to:\n\(outputFolder.path)")
            NSWorkspace.shared.activateFileViewerSelecting([outputFolder])
        } catch {
            showError(title: "Split Failed", message: error.localizedDescription)
            setActivity("Split failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Selection State

    private func setFiles(_ urls: [URL]) {
        var seen = Set<String>()
        selectedFiles = urls.filter { url in
            let path = url.path
            guard url.pathExtension.lowercased() == "pdf", !seen.contains(path) else {
                return false
            }
            seen.insert(path)
            return true
        }
        refreshSelectedFiles()
    }

    private func addFiles(_ urls: [URL]) {
        var seen = Set(selectedFiles.map(\.path))
        for url in urls {
            let path = url.path
            guard url.pathExtension.lowercased() == "pdf", !seen.contains(path) else {
                continue
            }
            selectedFiles.append(url)
            seen.insert(path)
        }
        refreshSelectedFiles()
    }

    private func refreshSelectedFiles(selecting selectedRow: Int? = nil) {
        let status = selectedFiles.isEmpty ? "No PDFs chosen yet" : "\(selectedFiles.count) PDF file(s) selected"
        filesTitleLabel.stringValue = "Selected PDFs - \(status)"
        filesTableView.reloadData()
        if let selectedRow, selectedFiles.indices.contains(selectedRow) {
            filesTableView.selectRowIndexes(IndexSet(integer: selectedRow), byExtendingSelection: false)
        }
        setActivity(selectedFiles.isEmpty ? "No PDF files loaded." : "Loaded \(selectedFiles.count) PDF file(s).")
    }

    // MARK: - Selected Files Table

    func numberOfRows(in tableView: NSTableView) -> Int {
        selectedFiles.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard selectedFiles.indices.contains(row), let identifier = tableColumn?.identifier else {
            return nil
        }

        switch identifier.rawValue {
        case "remove":
            let button = NSButton(image: removeIconImage(), target: self, action: #selector(removeFile(_:)))
            button.title = ""
            button.bezelStyle = .regularSquare
            button.isBordered = false
            button.controlSize = .small
            button.imagePosition = .imageOnly
            button.tag = row
            return button
        case "order":
            return tableLabel("\(row + 1)")
        default:
            let url = selectedFiles[row]
            return tableLabel("\(url.lastPathComponent)\n\(url.path)")
        }
    }

    // MARK: - Password Handling

    private func collectPasswords() throws -> [String: String] {
        var passwords: [String: String] = [:]
        var locked = lockedPDFs(passwords: passwords)
        if locked.isEmpty {
            setActivity("No password-protected PDFs found.")
            return passwords
        }

        for _ in 0..<3 {
            for url in locked {
                guard let password = promptForPassword(fileName: url.lastPathComponent) else {
                    throw AppError.cancelled
                }
                passwords[url.path] = password
            }

            locked = lockedPDFs(passwords: passwords)
            if locked.isEmpty {
                setActivity("All protected PDFs unlocked.")
                return passwords
            }

            showInfo(
                title: "Incorrect Password",
                message: "Could not unlock:\n\(locked.map(\.lastPathComponent).joined(separator: "\n"))\n\nPlease try again."
            )
        }

        throw AppError.message("Could not unlock one or more password-protected PDFs.")
    }

    private func lockedPDFs(passwords: [String: String]) -> [URL] {
        selectedFiles.filter { url in
            guard let document = PDFDocument(url: url) else {
                return false
            }
            if document.isLocked, let password = passwords[url.path] {
                _ = document.unlock(withPassword: password)
            }
            return document.isLocked
        }
    }

    // MARK: - Save/Open Panels

    private func chooseOutputURL(suggestedName: String, title: String) -> URL? {
        let panel = NSSavePanel()
        panel.title = title
        panel.nameFieldStringValue = suggestedName
        panel.allowedContentTypes = [.pdf]
        panel.directoryURL = selectedFiles.first?.deletingLastPathComponent()
        return panel.runModal() == .OK ? panel.url : nil
    }
    
    private func chooseCompressedOutputURL(for inputURL: URL) -> URL? {
        let baseName = inputURL.deletingPathExtension().lastPathComponent
        return chooseOutputURL(
            suggestedName: "\(baseName) - compressed.pdf",
            title: "Save compressed \(inputURL.lastPathComponent) as"
        )
    }

    private func chooseSplitOutputFolder() -> URL? {
        let panel = NSOpenPanel()
        panel.title = "Choose folder for split PDFs"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = selectedFiles.first?.deletingLastPathComponent()
        return panel.runModal() == .OK ? panel.url : nil
    }

    private func chooseCompressionLevel(for urls: [URL]) -> CompressionLevel? {
        let totalBytes = urls.reduce(Int64(0)) { partial, url in
            partial + (fileSize(url) ?? 0)
        }
        let alert = NSAlert()
        alert.messageText = "Choose Compression Level"
        alert.informativeText = "Estimated output size for selected file(s):\n\n" + CompressionLevel.allCases.map { level in
            "\(level.title): approx. \(formatBytes(Int64(Double(totalBytes) * level.estimatedRatio)))"
        }.joined(separator: "\n")
        alert.addButton(withTitle: "High")
        alert.addButton(withTitle: "Medium")
        alert.addButton(withTitle: "Low")
        alert.addButton(withTitle: "Cancel")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            return .high
        case .alertSecondButtonReturn:
            return .medium
        case .alertThirdButtonReturn:
            return .low
        default:
            return nil
        }
    }

    private func showSplitPlanner(for inputURL: URL, pageCount: Int) throws -> SplitPlan? {
        let alert = NSAlert()
        alert.messageText = "Split PDF"
        alert.informativeText = "\(inputURL.lastPathComponent) has \(pageCount) page(s). Enter comma-separated page groups. Examples: 1,2,3 or 1-3,4-6,7-end. Each group becomes one PDF."
        alert.addButton(withTitle: "Split")
        alert.addButton(withTitle: "Cancel")

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.spacing = 8
        stack.frame = NSRect(x: 0, y: 0, width: 420, height: 82)

        let rangeField = NSTextField(string: "1-end")
        rangeField.placeholderString = "Example: 1-3,4-6,7-end"
        let preview = NSTextField(labelWithString: "Preview: 1-end -> one PDF containing all pages")
        preview.textColor = .secondaryLabelColor
        preview.lineBreakMode = .byWordWrapping
        preview.maximumNumberOfLines = 2

        stack.addArrangedSubview(rangeField)
        stack.addArrangedSubview(preview)
        alert.accessoryView = stack

        guard alert.runModal() == .alertFirstButtonReturn else {
            return nil
        }
        return try PDFService.shared.parseSplitPlan(rangeField.stringValue, pageCount: pageCount)
    }

    private func fileSize(_ url: URL) -> Int64? {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        return values?.fileSize.map(Int64.init)
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    // MARK: - Finder And Dialog Helpers

    private func promptForPassword(fileName: String) -> String? {
        let alert = NSAlert()
        alert.messageText = "PDF Password Required"
        alert.informativeText = "Enter the password for:\n\(fileName)"
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")

        let passwordField = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        passwordField.placeholderString = "Password"
        alert.accessoryView = passwordField

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            return passwordField.stringValue
        }
        return nil
    }

    // Finder selection is still the only Automation-backed feature. macOS may
    // ask for permission the first time this AppleScript runs.
    private func finderSelection() throws -> [URL] {
        let script = """
        tell application "Finder"
            set selectedItems to selection
            set output to ""
            repeat with anItem in selectedItems
                set output to output & POSIX path of (anItem as alias) & linefeed
            end repeat
            return output
        end tell
        """

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]

        let output = Pipe()
        let errorOutput = Pipe()
        process.standardOutput = output
        process.standardError = errorOutput
        try process.run()
        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let data = errorOutput.fileHandleForReading.readDataToEndOfFile()
            let message = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            throw AppError.message(message?.isEmpty == false ? message! : "Could not read Finder selection.")
        }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        let text = String(data: data, encoding: .utf8) ?? ""
        return text.split(separator: "\n").map { URL(fileURLWithPath: String($0)) }
    }

    private func setActivity(_ message: String) {
        activityLabel.stringValue = message
    }

    private func showInfo(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .informational
        alert.runModal()
    }

    private func showError(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .critical
        alert.runModal()
    }


    // MARK: - Small UI Helpers

    private func primaryActionButton(title: String, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.controlSize = .large
        button.bezelStyle = .rounded
        button.bezelColor = .systemBlue
        button.contentTintColor = .white
        return button
    }

    private func label(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = NSFont.systemFont(ofSize: size, weight: weight)
        field.textColor = .labelColor
        field.lineBreakMode = .byWordWrapping
        field.maximumNumberOfLines = 0
        return field
    }

    private func tableLabel(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = NSFont.systemFont(ofSize: 12)
        field.textColor = .labelColor
        field.lineBreakMode = .byTruncatingMiddle
        field.maximumNumberOfLines = 2
        return field
    }

    private func removeIconImage() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size)
        image.lockFocus()

        NSColor.systemRed.setStroke()
        let path = NSBezierPath()
        path.lineWidth = 2.8
        path.lineCapStyle = .round
        path.move(to: NSPoint(x: 5, y: 5))
        path.line(to: NSPoint(x: 13, y: 13))
        path.move(to: NSPoint(x: 13, y: 5))
        path.line(to: NSPoint(x: 5, y: 13))
        path.stroke()

        image.unlockFocus()
        image.isTemplate = false
        return image
    }
}
