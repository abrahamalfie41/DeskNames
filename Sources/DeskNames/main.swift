import AppKit

// Entry point. `--diagnose` prints the detected Spaces and exits, which helps when
// a macOS update changes the private APIs. Otherwise start the menu bar app.
if CommandLine.arguments.contains("--diagnose") {
    if let result = SpacesReader().snapshot() {
        print("Detected \(result.desktops.count) Spaces; active ID: \(result.active)")
        for desktop in result.desktops {
            print("\(desktop.id) | \(desktop.key) | desktop \(desktop.number) | fullscreen \(desktop.fullscreen)")
        }
    } else {
        fputs("Unable to read Spaces. Run outside a restricted shell in a logged-in macOS desktop session; macOS API compatibility may also affect access.\n", stderr)
        exit(1)
    }
} else {
    LegacyDefaultsMigration.run()
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
