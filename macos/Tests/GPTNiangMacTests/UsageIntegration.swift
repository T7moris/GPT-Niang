#if USAGE_STANDALONE
import AppKit
import SwiftUI
import GPTNiangCore

@main @MainActor
enum UsageIntegration {
    static var count = 0
    static func check(_ label: String, _ ready: () -> Bool) async throws {
        for _ in 0..<250 {
            if ready() { count += 1; return }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        throw NSError(domain: label, code: 1)
    }
    static func main() async {
        do { try await run() }
        catch { print("Failed usage integration check", error); exit(1) }
    }
    static func run() async throws {
        _ = NSApplication.shared
        let args = CommandLine.arguments
        let resources = URL(fileURLWithPath: args[1], isDirectory: true).standardizedFileURL
        let data = URL(fileURLWithPath: args[2], isDirectory: true).standardizedFileURL
        let home = URL(fileURLWithPath: args[4], isDirectory: true).standardizedFileURL
        let sessions = home.appendingPathComponent("sessions")
        let alternate = data.appendingPathComponent("空账号")
        for folder in [sessions, alternate.appendingPathComponent("sessions")] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let stamp = ISO8601DateFormatter().string(from: Date())
        let test = """
        {"type":"session_meta","payload":{"id":"thread-A","model_provider":"relay","source":"cli"}}
        {"type":"turn_context","payload":{"turn_id":"t1","model":"model-a"}}
        {"timestamp":"\(stamp)","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":1000,"cached_input_tokens":500,"output_tokens":100},"last_token_usage":{"input_tokens":1000,"cached_input_tokens":500,"output_tokens":100}}}}
        """
        try Data((test + "\n").utf8).write(to: sessions.appendingPathComponent("a.jsonl"))
        let model = WidgetModel(dataDirectory: data, resources: resources)
        let store = UsageStore()
        defer { store.stop() }
        try await check("embedded node") { model.findNode()?.path == resources.deletingLastPathComponent().appendingPathComponent("Helpers/node").path }
        store.start(model)
        try await check("typed snapshot and local day") { store.snapshot?.today.input == 1000 && store.snapshot?.all.output == 100 }
        try await check("latest turn and missing rate") { store.snapshot?.selected?.turnUsage?.cached == 500 && store.snapshot?.selected?.cost?.unpricedTokens == 1100 }
        store.select(provider: "relay", thread: "thread-A")
        try await check("selector") { store.snapshot?.selected?.id == "thread-A" && store.snapshot?.providers == ["relay"] }
        var rate = UsageRate()
        rate.input = "1"; rate.cached = "0.2"; rate.output = "4"
        store.rates = [rate]; store.saveRates()
        try await check("save and calculate") { !store.saving && !store.edited && store.snapshot?.all.cost?.amounts.first?.amount == "0.001000" }
        store.rates[0].currency = "USD"; store.rates[0].output = "bad"; store.saveRates()
        try await check("reject invalid price and retain draft") { !store.saving && store.edited && store.error != nil && store.preferences?.rules.first?.currency == "CNY" }
        store.rates[0].output = "4"; store.saveRates()
        try await check("currency") { !store.edited && store.error == nil && store.snapshot?.today.cost?.amounts.first?.currency == "USD" }
        let view = NSHostingView(rootView: UsageView(store: store, model: model))
        let rect = NSRect(x: 0, y: 0, width: 780, height: 642)
        let window = NSWindow(contentRect: rect, styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.contentView = view
        window.setContentSize(rect.size)
        try await Task.sleep(nanoseconds: 100_000_000)
        view.layoutSubtreeIfNeeded()
        print("Window", view.bounds.size, "ideal", view.fittingSize)
        if let path = ProcessInfo.processInfo.environment["TEST_USAGE_IMAGE"], let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: bitmap)
            try bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        }
        try await check("panel fits") { view.bounds.size == rect.size }
        if let path = ProcessInfo.processInfo.environment["TEST_PRICE_IMAGE"] {
            let view = NSHostingView(rootView: UsageView(store: store, model: model, tab: 1))
            window.contentView = view
            window.setContentSize(rect.size)
            window.appearance = NSAppearance(named: .aqua)
            try await Task.sleep(nanoseconds: 300_000_000)
            view.layoutSubtreeIfNeeded()
            if let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: bitmap)
                try bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            }
        }
        store.selectHome(alternate.path)
        try await check("switch account without mixing") { store.snapshot?.all.input == 0 && store.snapshot?.home == alternate.path && store.provider == "*" }
        store.selectHome(nil)
        try await check("auto detect original home") { store.snapshot?.all.input == 1000 && store.snapshot?.home == home.path }
        store.stop(); store.start(model)
        try await check("reopen with same ledger and rates") { store.snapshot?.all.input == 1000 && store.preferences?.rules.first?.currency == "USD" }
        store.stop()
        // Exercise the shipped monitor with a synthetic completed turn. The
        // panel is transparent and the callback records taps without switching apps.
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.alphaValue = 0; panel.ignoresMouseEvents = true; panel.level = .normal
        let controller = CompletionNotificationController(model: model, panel: panel)
        defer { controller.stop(); panel.orderOut(nil) }
        var jumps = 0
        model.onReturnToCodex = { jumps += 1 }
        model.completionEnabled = true
        controller.tick(codexFrontmost: false, busy: false)
        try await check("completion baseline") { FileManager.default.fileExists(atPath: data.appendingPathComponent("completion-monitor-state.json").path) }
        let record: [String: Any] = ["timestamp": Date().timeIntervalSince1970 * 1000, "type": "event_msg",
                                    "payload": ["turn_id": "t1", "type": "task_complete"]]
        var line = try JSONSerialization.data(withJSONObject: record); line.append(10)
        let file = try FileHandle(forWritingTo: sessions.appendingPathComponent("a.jsonl"))
        try file.seekToEnd(); try file.write(contentsOf: line); try file.close()
        try await check("background notice appears without activation") {
            controller.tick(codexFrontmost: false, busy: false)
            return model.bubble && model.isCompletionMessage && controller.temporaryTopmost && !panel.ignoresMouseEvents && jumps == 0
        }
        model.clickBubble()
        try await check("click returns once and restores original layer") {
            jumps == 1 && !model.bubble && !controller.temporaryTopmost && panel.ignoresMouseEvents && panel.level == .normal && !panel.isVisible
        }
        print("PASS: \(count) native usage and completion checks")
    }
}
#endif
