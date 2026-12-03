import AppKit

// Exercise the same Launch Services route Finder uses, from the extracted release ZIP.
let url = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
let config = NSWorkspace.OpenConfiguration()
config.createsNewApplicationInstance = true
var app: NSRunningApplication?
var failure: Error?
NSWorkspace.shared.openApplication(at: url, configuration: config) { running, error in
    app = running
    failure = error
}
let deadline = Date().addingTimeInterval(30)
while failure == nil && app?.isTerminated != true && app?.isFinishedLaunching != true && Date() < deadline {
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
}
if let failure { throw failure }
guard let launched = app, launched.isFinishedLaunching, !launched.isTerminated,
      launched.bundleURL?.standardizedFileURL.path == url.path else {
    fatalError("VirtCam did not finish launching from the release archive.")
}
print("Launch Services started VirtCam from the packaged app.")
launched.terminate()
