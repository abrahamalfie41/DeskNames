import os

// Messages in the macOS unified log. To watch them live:
//   log stream --predicate 'subsystem == "io.github.abrahamalfie41.DeskNames"'
enum Log {
    private static let subsystem = "io.github.abrahamalfie41.DeskNames"
    static let spaces = Logger(subsystem: subsystem, category: "spaces")
    static let hud = Logger(subsystem: subsystem, category: "hud")
}
