import SwiftUI
import ServiceManagement
import GPTNiangCore

struct SettingsView: View {
    @ObservedObject var model: WidgetModel
    @ObservedObject var updater: NativeUpdater
    @State private var loginError: String?
    @State private var customInterval = ""
    @State private var intervalUnit = 60
    @State private var invalidInterval = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.text("GPT 娘")).font(.system(size: 27, weight: .semibold, design: .rounded))
                Text("macOS · \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")").font(.caption).foregroundStyle(.secondary)
                Spacer()
            }
            Text(model.text("讓小龍娘陪你掌握 Codex 額度。")).foregroundStyle(.secondary)
            HStack {
                Button { model.onUsage?() } label: { Label(model.text("用量与记账…"), systemImage: "chart.bar.xaxis") }
                Button { model.onSpeed?() } label: { Label(model.text("聊天速度…"), systemImage: "speedometer") }
                Spacer()
                Button { model.onRestart?() } label: { Label(model.text("重启 GPT 娘"), systemImage: "arrow.clockwise") }
            }.controlSize(.large)
            section1
            section2
            characterGallery
            section3
            musicSection
            automaticQuotes.animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: model.characterQuoteRepeat)
            section4
            section5
            if let error = model.settingsError { Text(error).font(.caption).foregroundStyle(.orange) }
            HStack {
                Button(model.text("開啟資料目錄")) { NSWorkspace.shared.open(model.dataDirectory) }
                Spacer()
                Button(model.text("重設位置")) { model.resetPosition() }
                Button(model.text("刷新額度")) { model.refresh() }
            }
            Text(model.text("額度可見時每 60 秒更新。使用目前 Codex 登入，不建立聊天或呼叫模型。"))
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(24) }.frame(width: 500, height: 700)
        .background(.regularMaterial)
        .onChange(of: model.characterQuoteRepeat) { _ in model.savePreferences() }
        .onChange(of: model.panelTheme) { _ in model.savePreferences() }
        .onChange(of: model.language) { _ in model.savePreferences() }
        .onChange(of: model.desktopTopmost) { _ in model.savePreferences() }
        .onChange(of: model.soundOn) { _ in model.audio.updateVolume(); model.savePreferences() }
        .onChange(of: model.hideMenu) { _ in model.savePreferences() }
        .onChange(of: model.completionEnabled) { _ in model.savePreferences() }
        .onChange(of: model.scale) { _ in model.savePreferences() }
        .onChange(of: model.bubbleScale) { _ in model.savePreferences() }
        .onChange(of: model.autoQuoteEnabled) { _ in model.savePreferences() }
        .onChange(of: model.autoQuoteIntervalSeconds) { _ in model.savePreferences() }
        .onChange(of: model.musicLights) { _ in model.savePreferences() }
        .onChange(of: model.volume) { _ in model.audio.updateVolume(); model.savePreferences() }
        .onChange(of: model.colorMode) { _ in model.updateAppearance(); model.savePreferences() }
        .onChange(of: model.fullChance) { _ in model.updateAppearance(); model.savePreferences() }
        .onChange(of: model.textChance) { _ in model.updateAppearance(); model.savePreferences() }
        .onChange(of: model.colorPaused) { _ in model.savePreferences() }
        .onChange(of: model.specialQuotes) { _ in model.updateAppearance(); model.savePreferences() }
        .onChange(of: model.bubbleTapAdvance) { _ in model.savePreferences() }
        .onChange(of: model.followCodex) { _ in model.savePreferences() }
    }

    private var section1: some View {
            GroupBox(model.text("版本與更新")) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(model.text("目前版本 %@", String(describing: updater.currentVersion)))
                        Spacer()
                        if updater.busy { ProgressView().controlSize(.small) }
                        Button(model.text("檢查更新")) { updater.check(manual: true) }.disabled(updater.busy)
                    }
                    Toggle(model.text(updater.checkOnly ? "自动检查官方正式版" : "自動檢查並安裝正式版"), isOn: $updater.automatic)
                    Text(updater.localizedStatus(model.language)).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Text(model.text(updater.checkOnly ? "这是本地定制版。检查只显示官方版本号，不会覆盖本机功能。" : "下載後關閉此視窗，掛件空閒時才會替換應用。確認新版啟動後清理上一版與下載缓存；偏好和語錄保留。"))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }.padding(10)
            }
    }

    private var section2: some View {
            GroupBox(model.text("界面语言")) {
                VStack(alignment: .leading, spacing: 10) {
                    Picker(model.text("菜单与面板外观"), selection: $model.panelTheme) {
                        Text(model.text("跟隨系統")).tag("system")
                        Text(model.text("浅色")).tag("light")
                        Text(model.text("深色")).tag("dark")
                    }.pickerStyle(.segmented)
                    Picker(model.text("界面语言"), selection: $model.language) {
                        ForEach(InterfaceLanguage.allCases, id: \.self) { Text(model.text($0.title)).tag($0) }
                    }
                }.padding(10)
            }
    }

    private var section3: some View {
            GroupBox(model.text("外觀與顯示")) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        ForEach([0.8, 1.0, 1.4], id: \.self) { value in
                            Button("\(Int(value * 100))%") { model.scale = value; model.bubbleScale = value }
                        }
                        Spacer()
                        Button(model.text("重置大小")) { model.scale = 1; model.bubbleScale = 1 }
                    }
                    Toggle(model.text("提示音"), isOn: $model.soundOn)
                    WidgetAudioMenu(audio: model.audio)
                    Toggle(model.text("隐藏设置按钮"), isOn: $model.hideMenu)
                    HStack { Text(model.text("角色大小")).frame(width: 70, alignment: .leading); Slider(value: $model.scale, in: 0.6...2.5, step: 0.1); Text("\(Int(model.scale * 100))% ").monospacedDigit().frame(width: 48) }
                    HStack { Text(model.text("气泡大小")).frame(width: 70, alignment: .leading); Slider(value: $model.bubbleScale, in: 0.6...2.5, step: 0.1); Text("\(Int(model.bubbleScale * 100))% ").monospacedDigit().frame(width: 48) }
                    Text(model.text("角色和气泡可分别调整；上方预设同时调整两者。窗口较小时会自动缩小以适应空间。"))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    HStack { Text(model.text("提示音量")).frame(width: 70, alignment: .leading); Slider(value: $model.volume, in: 0...1); Text(model.volume == 0 ? model.text("靜音") : "\(Int(model.volume * 100))% ").frame(width: 48) }
                    Picker(model.text("显示与位置"), selection: $model.followCodex) {
                        Text(model.text("仅在 Codex 窗口内")).tag(true)
                        Text(model.text("整个桌面自由拖动")).tag(false)
                    }.pickerStyle(.radioGroup)
                    if !model.followCodex { Toggle(model.text("始终置顶"), isOn: $model.desktopTopmost) }
                    Text(model.text("關閉後，掛件會固定在桌面；開啟時，Codex 隱藏或最小化後掛件也會隱藏。"))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if let note = model.trackingNote { Text(note).font(.caption).foregroundStyle(.orange) }
                    Toggle(model.text("回答结束提醒"), isOn: $model.completionEnabled)
                    Text(model.text("后台回答结束时短暂显示提醒。点击气泡返回 Codex，提醒本身不会切换窗口。"))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Toggle(model.text("登入 Mac 時自動開啟"), isOn: $model.loginRequested)
                        .onChange(of: model.loginRequested) { value in
                            do {
                                if value { try SMAppService.mainApp.register() }
                                else { try SMAppService.mainApp.unregister() }
                                model.savePreferences()
                                loginError = nil
                                if SMAppService.mainApp.status == .requiresApproval { loginError = model.text("請在系統設定的「登入項目」允許 GPT 娘。") }
                            } catch { loginError = model.text("登入項目設定失敗：%@", String(describing: error.localizedDescription)) }
                        }
                    if let loginError { Text(loginError).font(.caption).foregroundStyle(.orange) }
                }.padding(10)
            }
    }

    private var characterGallery: some View {
        GroupBox(model.text("角色图库")) {
            VStack(alignment: .leading, spacing: 10) {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 86))], spacing: 8) {
                        ForEach(model.characters) { record in
                            Button { model.selectCharacter(record) } label: {
                                VStack(spacing: 4) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04))
                                        if let image = model.characterThumbnails[record.id] {
                                            Image(nsImage: image).resizable().scaledToFit().padding(4)
                                        } else { Image(systemName: "photo.badge.exclamationmark").foregroundStyle(.secondary) }
                                    }.frame(height: 76)
                                    Text(record.isBuiltin ? model.text(record.name) : record.name).font(.caption).lineLimit(1)
                                }
                                .padding(5)
                                .background(model.selectedCharacterID == record.id ? Color.accentColor.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(model.selectedCharacterID == record.id ? Color.accentColor : .clear, lineWidth: 2))
                            }.buttonStyle(.plain)
                                .help(record.isBuiltin ? model.text(record.name) : record.name)
                                .accessibilityAddTraits(model.selectedCharacterID == record.id ? .isSelected : [])
                        }
                    }.padding(3)
                }.frame(height: model.characters.count > 4 ? 220 : 114)
                HStack {
                    Button(model.text("导入角色…")) { model.importCharacter() }
                    Spacer()
                    Button(model.text("撤销移除")) { model.undoCharacterRemoval() }.disabled(!model.canUndoCharacterRemoval)
                    Button(model.text("移除当前角色")) { model.removeSelectedCharacter() }
                        .disabled(model.selectedCharacterID == CharacterRecord.builtin.id)
                }
                Text(model.text("支持 PNG、JPG、BMP、GIF（首帧）。透明图片效果更好；导入后会保留独立副本。"))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.padding(10)
        }
    }

    private var automaticQuotes: some View {
        GroupBox(model.text("定时自动语录")) {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(model.text("自动显示一条语录"), isOn: $model.autoQuoteEnabled)
                HStack(spacing: 8) {
                    ForEach(AutoQuoteSchedule.intervals, id: \.self) { seconds in
                        Button(model.text("%@ 分钟", String(seconds / 60))) {
                            model.autoQuoteIntervalSeconds = Double(seconds); invalidInterval = false
                            customInterval = ""; intervalUnit = 60
                        }.buttonStyle(.bordered).tint(model.autoQuoteIntervalSeconds == Double(seconds) ? Color.accentColor : nil)
                    }
                    Spacer()
                    Text(model.text("当前每 %@ 秒", model.autoQuoteIntervalSeconds.formatted(.number.precision(.fractionLength(0...3)))))
                        .font(.callout).foregroundStyle(.secondary)
                }
                HStack {
                    TextField(model.text("自定义间隔"), text: $customInterval).textFieldStyle(.roundedBorder)
                        .onSubmit { applyInterval() }
                    Picker("", selection: $intervalUnit) {
                        Text(model.text("秒")).tag(1)
                        Text(model.text("分钟")).tag(60)
                        Text(model.text("小时")).tag(3600)
                    }.labelsHidden().frame(width: 92)
                    Button(model.text("应用间隔")) { applyInterval() }.disabled(customInterval.isEmpty)
                }
                Text(model.text("可设为 10 秒至 24 小时，支持小数，例如 1.5 分钟。"))
                    .foregroundStyle(invalidInterval ? Color.orange : Color.secondary).font(.caption)
                Divider()
                Toggle(model.text("点角色连续换语录"), isOn: $model.characterQuoteRepeat)
                if model.characterQuoteRepeat {
                    Text(model.text("首次点角色看额度，之后每次点角色换一句。点语录气泡收起。"))
                        .font(.caption).foregroundStyle(.secondary).transition(.opacity)
                }
                Toggle(model.text("點角色時也切換語錄／收起氣泡"), isOn: $model.bubbleTapAdvance)
                    .disabled(model.characterQuoteRepeat)
                Text(model.text("仅在挂件可见且空闲时计时，使用下方语录，显示约 5 秒。查看额度、操作角色或打开设置时暂停；恢复后重新计时。"))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.padding(10)
        }
    }

    private func applyInterval() {
        guard let seconds = AutoQuoteSchedule.parse(customInterval, multiplier: intervalUnit) else {
            invalidInterval = true; return
        }
        invalidInterval = false; model.autoQuoteIntervalSeconds = seconds
        model.savePreferences()
    }

    private var musicSection: some View {
        GroupBox(model.text("音乐律动")) {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(model.text("跟随系统播放的音乐律动"), isOn: Binding(
                    get: { model.music.enabled },set: { model.music.setEnabled($0) }))
                Toggle(model.text("舞台灯光与镜面球"), isOn: $model.musicLights)
                HStack {
                    Text(model.text(model.music.status)).font(.caption).foregroundStyle(.secondary)
                    if model.music.bpm > 0 { Text("\(model.music.bpm) BPM").font(.caption.monospacedDigit()) }
                    Spacer()
                    Button(model.text("重试音频连接")) { model.music.retry() }
                }
                Text(model.text("播放音乐后关闭设置即可看到动作；点击角色查看额度时暂停。支持拖动和松手回弹。关闭律动会回到原来的位置。"))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false,vertical: true)
                Text(model.text("首次开启需要 macOS 的「系统音频录制」权限。不使用麦克风，不保存或上传音频；每次启动应用后按需开启。"))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false,vertical: true)
                if let error = model.music.error { Text(error).font(.caption).foregroundStyle(.orange).textSelection(.enabled) }
                Button(model.text("打开系统音频权限设置")) {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") { NSWorkspace.shared.open(url) }
                }
            }.padding(10)
        }
    }

    private var section4: some View {
            GroupBox(model.text("原版流光效果")) {
                VStack(alignment: .leading, spacing: 10) {
                    Picker(model.text("配色模式"), selection: $model.colorMode) {
                        ForEach(ColorMode.allCases, id: \.self) { Text(model.text($0.title)).tag($0) }
                    }
                    Toggle(model.text("暫停流光"), isOn: $model.colorPaused)
                    HStack { Text(model.text("全身變色機率")); Slider(value: $model.fullChance, in: 0...100); Text(String(format: "%.1f%%", model.fullChance)).frame(width: 55) }
                    HStack { Text(model.text("僅文字變色機率")); Slider(value: $model.textChance, in: 0...100); Text(String(format: "%.1f%%", model.textChance)).frame(width: 55) }
                    TextField(model.text("特殊語錄（以換行分隔）"), text: $model.specialQuotes)
                }.padding(10)
            }
    }

    private var section5: some View {
            GroupBox(model.text("自訂語錄 · 每行一則")) {
                VStack(alignment: .leading, spacing: 10) {
                    TextEditor(text: $model.quoteText).font(.system(size: 13)).frame(height: 145)
                        .scrollContentBackground(.hidden).padding(4)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
                    HStack {
                        Button(model.text("還原內建語錄")) { model.resetQuotes() }
                        Spacer()
                        Button(model.text("撤销修改")) { model.loadQuotes() }.disabled(!model.hasPendingQuoteEdits)
                        Button(model.text("儲存語錄")) { model.saveQuotes() }.buttonStyle(.borderedProminent)
                    }
                }.padding(10)
            }
    }
}
