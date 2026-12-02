# Shared compiler flags for tools/build_app.sh and tools/run_tests.sh.
# Some Command Line Tools installations ship duplicate SwiftBridging module maps,
# which breaks compilation. A compiler-only overlay hides the duplicate without
# changing the installed toolchain.
SWIFTC_FLAGS=(-swift-version 5 -module-cache-path work/cache)
CLT_SWIFT_INCLUDE=/Library/Developer/CommandLineTools/usr/include/swift
if [[ -f $CLT_SWIFT_INCLUDE/module.modulemap && -f $CLT_SWIFT_INCLUDE/bridging.modulemap ]]; then
    mkdir -p work/toolchain
    print '// Provided by bridging.modulemap' > work/toolchain/empty.modulemap
    print "{\"version\": 0, \"roots\": [{\"type\": \"file\", \"name\": \"$CLT_SWIFT_INCLUDE/module.modulemap\", \"external-contents\": \"$PWD/work/toolchain/empty.modulemap\"}]}" > work/toolchain/overlay.json
    SWIFTC_FLAGS+=(-vfsoverlay work/toolchain/overlay.json)
fi
