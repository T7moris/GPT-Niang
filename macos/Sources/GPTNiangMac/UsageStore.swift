import AppKit
import Foundation
import GPTNiangCore

struct UsageRate: Codable, Equatable, Identifiable {
    // Identity stays stable while editing provider/model names.
    let id = UUID()
    var provider = "*", model = "*", currency = "CNY"
    var input = "", cached = "", cacheWrite = "", output = ""
    enum CodingKeys: CodingKey { case provider, model, currency, input, cached, cacheWrite, output }
}

struct LedgerPreferences: Codable, Equatable {
    var codexHome: String?
    var rules: [UsageRate] = []
}
struct LedgerCost: Decodable {
    struct Amount: Decodable { let currency: String, amount: String }
    let amounts: [Amount]
    let unpricedTokens: Int64
}
struct LedgerCounts: Decodable {
    let input, output, cached, cacheWrite, reasoning: Int64
    let cost: LedgerCost?
}
struct LedgerSnapshot: Decodable {
    struct Thread: Decodable, Identifiable {
        let id, provider, model: String
        let title: String?
        var label: String {
            let name = title.flatMap { $0.isEmpty ? nil : $0 } ?? String(id.prefix(12))
            return name + " · " + model
        }
    }
    struct Detail: Decodable {
        let id, provider, model: String
        let title: String?
        let total, turnUsage: LedgerCounts?
        let cost: LedgerCost?
        let missingBaseline, counterReset: Bool
    }
    let home: String
    let scanning: Bool
    let pendingBytes: Int64
    let sourceFiles: Int
    let providers: [String]
    let threads: [Thread]
    let selected: Detail?
    let today, all: LedgerCounts
    let error: String?
}
struct LedgerResponse: Decodable {
    let preferences: LedgerPreferences
    let snapshot: LedgerSnapshot?
    let requestId: Int?
    let error: String?
    let ok: Bool
}

@MainActor
final class UsageStore: ObservableObject {
    @Published private(set) var snapshot: LedgerSnapshot?
    @Published private(set) var preferences: LedgerPreferences?
    @Published private(set) var error: String?
    @Published private(set) var saving = false
    @Published private(set) var provider = "*"
    @Published private(set) var thread = ""
    @Published var rates: [UsageRate] = []
    private var pending = Data()
    private var process: Process?
    private var output: Pipe?
    private var input: Pipe?
    private var generation = 0
    private var request = 0
    private var saveID: Int?
    private var selectionID: Int?
    private var lastRequestError: String?
    private var language = InterfaceLanguage.system
    var edited: Bool { preferences.map { $0.rules != rates } ?? false }
    var running: Bool { process?.isRunning == true }

    func start(_ model: WidgetModel) {
        guard !running else { return }
        stop(preserveDraft: edited)
        language = model.language
        guard let node = model.findNode() else { error = language.text("找不到用量统计所需的运行环境。"); return }
        let task = Process(), stdin = Pipe(), stdout = Pipe(), token = generation
        task.executableURL = node
        task.arguments = [model.resources.appendingPathComponent("Backend/src/usage-bridge.mjs").path, model.dataDirectory.path]
        task.standardInput = stdin; task.standardOutput = stdout; task.standardError = FileHandle.nullDevice
        task.environment = model.backendEnvironment
        task.qualityOfService = .utility
        error = nil
        // A single sequential reader handles UTF-8 and JSON split across writes.
        do {
            try task.run()
            process = task; input = stdin; output = stdout
            let pipe = stdout.fileHandleForReading
            DispatchQueue.global(qos: .utility).async { [weak self] in
                while true {
                    let bytes = pipe.availableData
                    if bytes.isEmpty { break }
                    DispatchQueue.main.async { [weak self] in
                        guard let self, self.generation == token else { return }
                        self.consume(bytes)
                    }
                }
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.generation == token else { return }
                    self.stop(preserveDraft: self.edited)
                    self.error = self.language.text("用量读取已停止，请重试。")
                }
            }
        } catch { self.error = error.localizedDescription }
    }
    func stop(preserveDraft: Bool = false) {
        generation += 1
        let old = process
        try? input?.fileHandleForWriting.close()
        if let old {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if old.isRunning { old.terminate() } }
        }
        process = nil; input = nil; output = nil; pending.removeAll()
        if !preserveDraft { preferences = nil; snapshot = nil; rates = [] }
        saving = false; saveID = nil
        thread = ""; provider = "*"; selectionID = nil; lastRequestError = nil
    }
    private func consume(_ data: Data) {
        pending.append(data)
        if pending.count > 4 * 1024 * 1024 { stop(preserveDraft: edited); error = language.text("用量数据过大，请重试。"); return }
        while let end = pending.firstIndex(of: 10) {
            let line = pending[..<end]; pending.removeSubrange(...end)
            guard let result = try? JSONDecoder().decode(LedgerResponse.self, from: line) else {
                error = language.text("无法解析用量记录。"); continue
            }
            if preferences == nil { preferences = result.preferences; rates = result.preferences.rules }
            if let id = result.requestId {
                if id == saveID {
                    saveID = nil; saving = false
                    if result.ok {
                        if result.preferences.codexHome != preferences?.codexHome { provider = "*"; thread = "" }
                        preferences = result.preferences; rates = result.preferences.rules
                    }
                }
                if id == selectionID { selectionID = nil }
                lastRequestError = result.error
            }
            // A periodic result queued before a selection must not relabel
            // the previous conversation's totals as the newly selected one.
            if selectionID == nil { snapshot = result.snapshot }
            error = lastRequestError ?? result.error ?? result.snapshot?.error
        }
    }
    @discardableResult private func send(_ op: String, _ value: Any) -> Int? {
        guard let input, running else { error = language.text("用量读取已停止，请重试。"); return nil }
        request += 1
        do {
            var bytes = try JSONSerialization.data(withJSONObject: ["op":op, "requestId":request, "value":value])
            guard bytes.count <= 256 * 1024 else { throw CocoaError(.fileWriteOutOfSpace) }
            bytes.append(10)
            try input.fileHandleForWriting.write(contentsOf: bytes)
            lastRequestError = nil; error = nil
            return request
        } catch { self.error = error.localizedDescription; return nil }
    }
    func select(provider: String, thread: String) {
        self.provider = provider; self.thread = thread
        selectionID = send("select", ["provider":provider, "id":thread])
    }
    func save(_ next: LedgerPreferences) {
        guard !saving, let bytes = try? JSONEncoder().encode(next),
              let payload = try? JSONSerialization.jsonObject(with: bytes) else { return }
        saveID = send("save", payload); saving = saveID != nil
    }
    func saveRates() { save(LedgerPreferences(codexHome: preferences?.codexHome, rules: rates)) }
    func selectHome(_ path: String?) {
        guard var source = preferences, !edited else { return }
        source.codexHome = path
        save(source)
    }
    func chooseHome() {
        let dialog = NSOpenPanel()
        dialog.canChooseDirectories = true; dialog.canChooseFiles = false
        dialog.allowsMultipleSelection = false; dialog.showsHiddenFiles = true
        dialog.title = language.text("选择 Codex 数据目录")
        if let path = snapshot?.home { dialog.directoryURL = URL(fileURLWithPath: path) }
        if dialog.runModal() == .OK, let url = dialog.url { selectHome(url.resolvingSymlinksInPath().path) }
    }
}
