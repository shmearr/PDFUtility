import AppKit

// If the user launched the app with command-line arguments (other than the executable path),
// route to the CLI handler instead of launching the GUI.
if CommandLine.arguments.count > 1 {
    let secondArg = CommandLine.arguments[1]
    // macOS occasionally launches GUI apps with a default argument like "-NSDocumentRevisionsDebugMode" or "-psn_x_xxxx".
    // We only trigger CLI if the argument matches our expected subcommands or help flags.
    if secondArg.hasPrefix("--") || secondArg == "-h" {
        CLI.run(arguments: CommandLine.arguments)
    }
}

// Otherwise, launch the standard AppKit GUI.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
