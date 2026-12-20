// Called by bundle.sh after signing and verifying a same-volume staging bundle.
import AppKit
import Darwin

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

guard CommandLine.arguments.count == 4 else {
    fail("Usage: swift scripts/install-bundle.swift STAGED_APP DESTINATION BUNDLE_ID")
}
let staged = URL(fileURLWithPath: CommandLine.arguments[1])
let destination = URL(fileURLWithPath: CommandLine.arguments[2])
let identifier = CommandLine.arguments[3]
let files = FileManager.default

guard staged.lastPathComponent == destination.lastPathComponent,
      Bundle(url: staged)?.bundleIdentifier == identifier else {
    fail("Unexpected staged app identity at \(staged.path)")
}
let replacing = files.fileExists(atPath: destination.path)
if replacing {
    guard (try? destination.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == false,
          Bundle(url: destination)?.bundleIdentifier == identifier else {
        fail("Refusing to replace a link or unrelated app at \(destination.path)")
    }
}

// Do not quit development instances, other copies, or launch a stopped release.
var restart = false
if replacing && destination.path == "/Applications/Iris.app" {
    let running = NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
        .filter { $0.bundleURL?.standardizedFileURL == destination.standardizedFileURL }
    if !running.isEmpty {
        for app in running where !app.isTerminated {
            guard app.terminate() else { fail("Iris declined to quit. Installation cancelled.") }
        }
        let deadline = Date().addingTimeInterval(10)
        while running.contains(where: { !$0.isTerminated }) {
            guard Date() < deadline else { fail("Iris is still running. Installation cancelled.") }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        restart = true
    }
}

// If the swap fails the existing app stays in place. On success the old bundle
// occupies the staging path, which bundle.sh removes on exit.
let flags = UInt32(replacing ? RENAME_SWAP : RENAME_EXCL)
let result = renamex_np(staged.path, destination.path, flags)
let savedError = errno
if restart {
    let launch = Process()
    launch.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    launch.arguments = ["-g", destination.path]
    try launch.run()
    launch.waitUntilExit()
    if launch.terminationStatus != 0 { fail("Could not reopen \(destination.path)") }
}
if result != 0 { fail("Could not install \(destination.path): \(String(cString: strerror(savedError)))") }
