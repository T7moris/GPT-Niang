import SwiftUI
import GPTNiangCore

struct UsageView: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var model: WidgetModel
    @State var tab = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private func t(_ value: String) -> String { model.text(value) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(t("用量与记账"), systemImage: "chart.bar.xaxis")
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                Spacer()
                Picker("", selection: $tab) {
                    Text(t("用量概览")).tag(0)
                    Text(t("计价规则")).tag(1)
                }.labelsHidden().pickerStyle(.segmented).fixedSize()
            }
            if let error = store.error {
                HStack {
                    Label(t(error), systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                    Spacer()
                    if !store.running { Button(t("重试")) { store.start(model) } }
                }.fixedSize(horizontal: false, vertical: true)
            }
            if let snapshot = store.snapshot {
                Group {
                    if tab == 0 { overview(snapshot) } else { editor }
                }.disabled(!store.running)
            } else if store.error == nil {
                ProgressView(t("正在读取本地用量…")).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.preferences != nil { directory }
            Spacer(minLength: 0)
            Divider()
            HStack {
                Text(t("费用按自填单价在本机估算，订阅额度请看龙娘气泡。")).font(.caption).foregroundStyle(.secondary)
                Spacer()
                if let s = store.snapshot {
                    if s.scanning { ProgressView().controlSize(.small) }
                    Text(s.scanning ? model.text("还需读取 %@", ByteCountFormatter.string(fromByteCount: s.pendingBytes, countStyle: .file)) :
                         model.text("%@ 份本地日志", String(s.sourceFiles))).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(22).frame(minWidth: 720, minHeight: 550)
        .background(.regularMaterial)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: tab)
    }
    private var directory: some View {
        HStack {
            Image(systemName: "folder")
            Text(store.snapshot?.home ?? store.preferences?.codexHome ?? "~/.codex")
                .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
            Spacer()
            Button(t("选择目录…")) { store.chooseHome() }
            Button(t("恢复自动识别")) { store.selectHome(nil) }.disabled(store.preferences?.codexHome == nil)
        }.font(.callout).foregroundStyle(.secondary).disabled(store.edited || store.saving)
    }
    private func overview(_ s: LedgerSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                directory
                HStack(spacing: 12) {
                    Picker(t("服务商"), selection: Binding(get: { store.provider }, set: { store.select(provider: $0, thread: "") })) {
                        Text(t("全部服务商")).tag("*")
                        ForEach(s.providers.filter { $0 != "*" }, id: \.self) { name in Text(name == "unknown" ? t("日志未标注") : name).tag(name) }
                    }.frame(width: 192)
                    Picker(t("对话"), selection: Binding(get: { store.thread }, set: { store.select(provider: store.provider, thread: $0) })) {
                        Text(t("自动跟随最近活动")).tag("")
                        if !store.thread.isEmpty && !s.threads.contains(where: { $0.id == store.thread }) {
                            Text(t("已选对话不在列表中")).tag(store.thread)
                        }
                        ForEach(s.threads) { item in Text(String(item.label.prefix(72))).tag(item.id) }
                    }.lineLimit(1)
                }.disabled(store.saving)
                if let detail = s.selected {
                    HStack {
                        Text((detail.title?.isEmpty == false ? detail.title : nil) ?? String(detail.id.prefix(12)))
                            .font(.headline).lineLimit(1).truncationMode(.tail)
                        Spacer()
                        Text([detail.provider, detail.model].map { $0 == "unknown" ? t("日志未标注") : $0 }.joined(separator: " / ")).foregroundStyle(.secondary).lineLimit(1)
                    }.help(detail.title ?? detail.id)
                } else {
                    Text(t(s.sourceFiles == 0 ? "未找到对话日志，请检查数据目录。" : "暂时没有匹配的主对话。")).foregroundStyle(.secondary)
                }
                LazyVGrid(columns: [GridItem(.flexible(),spacing: 14), GridItem(.flexible())], spacing: 14) {
                    card("所选对话累计", "bubble.left.and.bubble.right", s.selected?.total, s.selected?.cost, .indigo)
                    card("最近一轮", "arrow.turn.down.right", s.selected?.turnUsage, nil, .teal)
                    card("今日已记录", "sun.max", s.today, s.today.cost, .orange)
                    card("账本累计", "books.vertical", s.all, s.all.cost, .purple)
                }
                if s.selected?.missingBaseline == true || s.selected?.counterReset == true {
                    Text(t("日志包含继承用量或计数重置，无法验证的部分未计费。")).foregroundStyle(.orange).font(.callout)
                }
                Text(t("自动跟随最近有记录的对话，也可手动选择。对话只统计自身，账本包含子代理并去除重复记录。缓存已包含在输入中，推理已包含在输出中。"))
                    .foregroundStyle(.secondary).font(.callout).fixedSize(horizontal: false, vertical: true)
                if store.edited { Text(t("有未保存的计价规则，请先保存或撤销再切换目录。")).foregroundStyle(.orange) }
            }.padding(.vertical, 3)
        }
    }
    private func card(_ title: String, _ symbol: String, _ counts: LedgerCounts?, _ cost: LedgerCost?, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(t(title), systemImage: symbol).foregroundStyle(tint).font(.headline)
            if let c = counts {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text((c.input + c.output).formatted()).font(.system(size: 25, weight: .semibold, design: .rounded))
                    Text("tokens").foregroundStyle(.secondary).font(.caption)
                }.lineLimit(1).minimumScaleFactor(0.7)
                HStack {
                    Text(t("输入") + " " + c.input.formatted())
                    Spacer()
                    Text(t("输出") + " " + c.output.formatted())
                }.font(.callout).lineLimit(1).minimumScaleFactor(0.75)
                HStack {
                    Text(t("缓存读取") + " " + c.cached.formatted())
                    Spacer()
                    Text(t("推理") + " " + c.reasoning.formatted())
                }.font(.caption).foregroundStyle(.secondary)
                if let cost {
                    if !cost.amounts.isEmpty {
                        Text(t("估算") + "  " + cost.amounts.map { ($0.currency == "CNY" ? "¥" : "$") + $0.amount }.joined(separator: "  ·  "))
                            .font(.callout.weight(.medium)).textSelection(.enabled)
                    }
                    if cost.unpricedTokens > 0 {
                        Text(model.text("%@ tokens 未设单价", cost.unpricedTokens.formatted())).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } else { Text(t("暂无可靠计数")).foregroundStyle(.secondary) }
            Spacer(minLength: 0)
        }
        .monospacedDigit().padding(15).frame(maxWidth: .infinity, minHeight: 157, maxHeight: .infinity, alignment: .topLeading)
        .background(tint.opacity(0.065), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(tint.opacity(0.18)))
    }
    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(t("每百万 tokens 的价格")).font(.headline)
            Text(t("服务商和模型可用 * 通配。留空的缓存价格沿用普通输入单价。可添加最多 100 条规则，小数最多 6 位。"))
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if store.rates.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "tag").font(.largeTitle).foregroundStyle(.secondary)
                    Text(t("未设置单价时仅统计用量")).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach($store.rates) { $rate in
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    field("服务商", $rate.provider)
                                    field("模型", $rate.model)
                                    Picker(t("币种"), selection: $rate.currency) {
                                        Text("CNY ¥").tag("CNY"); Text("USD $").tag("USD")
                                    }.labelsHidden().frame(width: 108)
                                    Button(role: .destructive) { store.rates.removeAll { $0.id == rate.id } } label: {
                                        Image(systemName: "trash")
                                    }.help(t("移除单价"))
                                }
                                HStack {
                                    field("普通输入", $rate.input); field("缓存读取", $rate.cached)
                                    field("缓存写入", $rate.cacheWrite); field("输出", $rate.output)
                                }
                            }.padding(14).background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
            }
            HStack {
                Button { store.rates.append(UsageRate()) } label: { Label(t("添加单价"), systemImage: "plus") }.disabled(store.rates.count >= 100)
                Spacer()
                Button(t("撤销修改")) { store.rates = store.preferences?.rules ?? [] }.disabled(!store.edited)
                Button(t("保存单价")) { store.saveRates() }.buttonStyle(.borderedProminent).disabled(!store.edited)
            }
        }.disabled(store.saving || store.preferences == nil)
    }
    private func field(_ label: String, _ binding: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(t(label)).font(.caption).foregroundStyle(.secondary)
            TextField(t(label), text: binding).textFieldStyle(.roundedBorder)
        }
    }
}
