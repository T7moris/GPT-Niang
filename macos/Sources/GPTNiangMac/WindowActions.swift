import AppKit
import GPTNiangCore

/// Keep window activation strictly behind a click on a completion bubble.
@MainActor
enum CompanionActions {
    static func returnToCodex() {
        let id = "com.openai.codex"
        if let app = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: { !$0.isTerminated }) {
            app.unhide()
            if app.activate(options: [.activateIgnoringOtherApps]) { return }
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { NSSound.beep(); return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, error in
            if error != nil { NSSound.beep() }
        }
    }

    static func restart(model: WidgetModel, diagnostics: URL?) throws {
        let app = Bundle.main.bundleURL
        let helper = app.appendingPathComponent("Contents/Helpers/GPTNiangUpdater")
        guard app.pathExtension == "app", FileManager.default.isExecutableFile(atPath: helper.path),
              let executable = Bundle.main.executableURL, FileManager.default.isExecutableFile(atPath: executable.path) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let task = Process()
        task.executableURL = helper
        task.arguments = ["--restart", String(getpid()), model.dataDirectory.path] + (diagnostics.map { [$0.path] } ?? [])
        task.environment = model.backendEnvironment
        task.standardInput = FileHandle.nullDevice; task.standardOutput = FileHandle.nullDevice; task.standardError = FileHandle.nullDevice
        try task.run()
    }
}
