#!/bin/zsh
# Runs the test suite without SwiftPM, for machines where `swift test` is unavailable
# (for example a Command Line Tools install without a working SwiftPM).
# CI uses `swift test`; both run the same files in Tests/DeskNamesTests.
set -euo pipefail
cd "${0:A:h}/.."
source tools/swiftc_flags.sh
SWIFTC_FLAGS+=(-target "$(uname -m)-apple-macosx13.0")

OUT=work/tests
mkdir -p "$OUT"
FRAMEWORKS=$(dirname "$(xcrun --find swiftc)")/../../Library/Developer/Frameworks
[[ -d $FRAMEWORKS ]] || FRAMEWORKS=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
PLUGINS=$(dirname "$(xcrun --find swiftc)")/../lib/swift/host/plugins/testing
APP_SOURCES=(${(f)"$(find Sources/DeskNames -name '*.swift' ! -name main.swift | sort)"})

# 1. The app code (minus its entry point) as a testable library module.
swiftc "${SWIFTC_FLAGS[@]}" -parse-as-library -enable-testing -module-name DeskNames \
    -emit-library -static -emit-module -emit-module-path "$OUT/DeskNames.swiftmodule" \
    "${APP_SOURCES[@]}" -o "$OUT/libDeskNames.a"

# 2. The tests plus a tiny Swift Testing entry point.
print 'import Testing
@main struct Runner { static func main() async { await Testing.__swiftPMEntryPoint() as Never } }' > "$OUT/Runner.swift"
swiftc "${SWIFTC_FLAGS[@]}" -parse-as-library -I "$OUT" -L "$OUT" -lDeskNames \
    -F "$FRAMEWORKS" -Xlinker -rpath -Xlinker "$FRAMEWORKS" -plugin-path "$PLUGINS" \
    Tests/DeskNamesTests/*.swift "$OUT/Runner.swift" -o "$OUT/DeskNamesTests"

"$OUT/DeskNamesTests"
