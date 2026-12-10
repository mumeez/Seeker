import SwiftUI
import AppKit
import SeekerCore

enum SeekerSettingsTab: String, CaseIterable, Identifiable {
    case general = "General"
    case eink = "E-Ink & Type"
    case appIcon = "App Icon"
    case keybinds = "Keybinds & Config"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .eink: return "book.pages"
        case .appIcon: return "app.badge"
        case .keybinds: return "keyboard"
        }
    }
}

struct SettingsView: View {
    @Bindable var store: SeekerStore
    @State private var selectedTab: SeekerSettingsTab = .eink
    @AppStorage(ZenEInk.storageKey) private var zenEInkMode = false
    @AppStorage(ZenEInk.paperMatteKey) private var paperMatte = 0.5
    @AppStorage(ZenEInk.inkCrispnessKey) private var inkCrispness = 0.5
    @AppStorage(ZenEInk.focusDimKey) private var zenFocusDim = true

    var body: some View {
        ZStack {
            Color.black.opacity(0.38)
                .ignoresSafeArea()
                .onTapGesture { store.showSettings = false }

            HStack(spacing: 0) {
                // Left Settings Sidebar (Diver sibling layout)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 9) {
                        if let url = store.appIcon.imageURL(), let img = NSImage(contentsOf: url) {
                            Image(nsImage: img)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 28, height: 28)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Seeker")
                                .font(.system(.callout, design: .rounded).weight(.bold))
                                .foregroundStyle(store.theme.ink)
                            Text("Settings")
                                .font(.caption2)
                                .foregroundStyle(store.theme.inkMuted)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 14)
                    .padding(.bottom, 10)

                    ForEach(SeekerSettingsTab.allCases) { tab in
                        Button {
                            selectedTab = tab
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: tab.icon)
                                    .font(.callout)
                                    .foregroundStyle(selectedTab == tab ? store.theme.accent : store.theme.inkMuted)
                                    .frame(width: 18)
                                Text(tab.rawValue)
                                    .font(.callout.weight(selectedTab == tab ? .semibold : .regular))
                                    .foregroundStyle(store.theme.ink)
                                Spacer()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(selectedTab == tab ? store.theme.selection : .clear)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    Button {
                        store.showSettings = false
                    } label: {
                        Text("Done")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(store.theme.accent)
                            .foregroundStyle(store.theme.accentForeground)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                    .padding(10)
                }
                .frame(width: 192)
                .background(store.theme.sidebar)

                Rectangle()
                    .fill(store.theme.border)
                    .frame(width: 1)

                // Right Content Area
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        switch selectedTab {
                        case .general: generalTab
                        case .eink: einkTab
                        case .appIcon: appIconTab
                        case .keybinds: keybindsTab
                        }
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(store.theme.paper)
            }
            .frame(width: 750, height: 540)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(store.theme.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.28), radius: 24, y: 10)
        }
        .onKeyPress(.escape) {
            store.showSettings = false
            return .handled
        }
    }

    // MARK: - General

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            header("General", subtitle: "Configure where Seeker stores your Markdown notes and EPUB library.")

            settingsCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Notes Folder")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(store.theme.ink)
                    HStack(spacing: 8) {
                        TextField("~/Documents/Seeker/Notes", text: $store.notesFolderPath)
                            .textFieldStyle(.plain)
                            .font(.system(.callout, design: .monospaced))
                            .foregroundStyle(store.theme.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(store.theme.paper)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                            .onSubmit {
                                store.saveConfig()
                                store.loadNotesList()
                            }

                        Button("Choose…") {
                            store.chooseNotesFolder()
                        }
                        .buttonStyle(SeekerPillButtonStyle(theme: store.theme, active: false))
                    }
                }

                Divider().overlay(store.theme.border)

                VStack(alignment: .leading, spacing: 8) {
                    Text("EPUB Library Folder")
                        .font(.callout.weight(.medium))
                        .foregroundStyle(store.theme.ink)
                    TextField("~/Documents/Seeker/Library", text: $store.libraryFolderPath)
                        .textFieldStyle(.plain)
                        .font(.system(.callout, design: .monospaced))
                        .foregroundStyle(store.theme.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(store.theme.paper)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                        .onSubmit {
                            store.saveConfig()
                            store.loadLibrary()
                        }
                }

                Divider().overlay(store.theme.border)

                settingRow("Auto-Save Existing Notes", subtitle: "Continuously saves changes after you pause typing") {
                    Toggle("", isOn: $store.autoSave)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(store.theme.accent)
                        .onChange(of: store.autoSave) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Show Bible Tab", subtitle: "Display the bottom-center Bible button (always reachable via ⌘⇧B)") {
                    Toggle("", isOn: $store.showBibleTab)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(store.theme.accent)
                        .onChange(of: store.showBibleTab) { _, enabled in
                            if !enabled && store.mode == .bible {
                                store.mode = store.previousModeBeforeBible == .bible ? .editor : store.previousModeBeforeBible
                            }
                            store.saveConfig()
                        }
                }

                Divider().overlay(store.theme.border)

                settingRow("Typewriter Haptic Feedback", subtitle: "Subtle Force Touch trackpad tap on every keystroke in Typewriter & Terminal modes") {
                    Toggle("", isOn: $store.typewriterHapticsEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(store.theme.accent)
                        .onChange(of: store.typewriterHapticsEnabled) { _, _ in store.saveConfig() }
                }
            }
        }
    }

    // MARK: - E-Ink & Typography

    private var einkTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            header("E-Ink & Typography", subtitle: "Calibrated matte paper tones, frontlight warmth, and tactile grain.")

            // E-Ink Theme Cards
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                ForEach(SeekerTheme.all) { t in
                    let isSelected = t.id == store.theme.id
                    Button {
                        withAnimation(.easeInOut(duration: 0.12)) { store.setTheme(t) }
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 5) {
                                Circle().fill(t.ink).frame(width: 9, height: 9)
                                Circle().fill(t.inkMuted).frame(width: 9, height: 9)
                                Circle().fill(t.accent).frame(width: 9, height: 9)
                                Spacer()
                                Text(t.isDark ? "NIGHT" : "PAPER")
                                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                                    .foregroundStyle(t.inkMuted)
                            }
                            Text(t.name)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(t.ink)
                            Text(t.subtitle)
                                .font(.system(size: 10))
                                .foregroundStyle(t.inkMuted)
                                .lineLimit(1)
                        }
                        .padding(10)
                        .background(t.paper)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(isSelected ? t.accent : t.border, lineWidth: isSelected ? 2 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            settingsCard {
                settingRow("Frontlight Warmth", subtitle: "\(Int(store.paperWarmth * 100))% — dual-LED warm frontlight that preserves crisp ink") {
                    Slider(value: $store.paperWarmth, in: 0...1)
                        .frame(width: 180)
                        .tint(store.theme.accent)
                        .onChange(of: store.paperWarmth) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Matte Paper Grain", subtitle: "\(Int(store.paperGrain * 100))% — multi-scale micro-capsule texture & organic paper fiber") {
                    Slider(value: $store.paperGrain, in: 0...1)
                        .frame(width: 180)
                        .tint(store.theme.accent)
                        .onChange(of: store.paperGrain) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Paper Matte Falloff", subtitle: "\(Int(paperMatte * 100))% — gentle ambient diffuse edge falloff") {
                    Slider(value: $paperMatte, in: 0...1)
                        .frame(width: 180)
                        .tint(store.theme.accent)
                }

                Divider().overlay(store.theme.border)

                settingRow("Ink Crispness", subtitle: crispnessLabel) {
                    Slider(value: $inkCrispness, in: 0...1)
                        .frame(width: 180)
                        .tint(store.theme.accent)
                }
            }

            settingsCard {
                settingRow("Zen E-Ink Mode", subtitle: "Deep distraction-free e-paper immersion in Editor & Reader (⌥⌘Z)") {
                    Toggle("", isOn: Binding(
                        get: { zenEInkMode },
                        set: { enabled in
                            if enabled {
                                if store.mode != .editor && store.mode != .reader {
                                    store.mode = .editor
                                    store.editorFocusTrigger += 1
                                }
                                ZenEInk.prepareEntry(store: store)
                            }
                            withAnimation(ZenEInk.animation) { zenEInkMode = enabled }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(store.theme.accent)
                }

                Divider().overlay(store.theme.border)

                settingRow("Zen Paragraph Focus", subtitle: "Gently dims surrounding paragraphs while writing in Zen Markdown") {
                    Toggle("", isOn: $zenFocusDim)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(store.theme.accent)
                }
            }

            settingsCard {
                settingRow("Typeface", subtitle: "Shared across Markdown editor and E-Reader") {
                    Picker("", selection: $store.font) {
                        ForEach(SeekerFont.allCases) { f in
                            Text(f.displayName).tag(f)
                        }
                    }
                    .frame(width: 170)
                    .onChange(of: store.font) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Font Size", subtitle: "\(Int(store.fontSize)) pt") {
                    Slider(value: $store.fontSize, in: 13...30, step: 1)
                        .frame(width: 180)
                        .tint(store.theme.accent)
                        .onChange(of: store.fontSize) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                settingRow("Line Spacing", subtitle: String(format: "%.2fx", store.lineSpacing)) {
                    Slider(value: $store.lineSpacing, in: 1.25...2.1)
                        .frame(width: 180)
                        .tint(store.theme.accent)
                        .onChange(of: store.lineSpacing) { _, _ in store.saveConfig() }
                }

                Divider().overlay(store.theme.border)

                VStack(alignment: .leading, spacing: 10) {
                    settingRow(
                        "Reading Width & Margins",
                        subtitle: ReadingWidthPreset.isFullWidth(store.columnWidth)
                            ? "Full width — minimal side margins in E-Reader & Bible"
                            : "\(Int(store.columnWidth)) px measure — applies live to Editor, E-Reader & Bible"
                    ) {
                        Slider(value: $store.columnWidth, in: 500...1440, step: 20)
                            .frame(width: 180)
                            .tint(store.theme.accent)
                            .onChange(of: store.columnWidth) { _, _ in store.saveConfig() }
                    }

                    HStack(spacing: 6) {
                        ForEach(ReadingWidthPreset.allCases) { preset in
                            let isSelected = ReadingWidthPreset.nearest(to: store.columnWidth) == preset
                            Button(preset.displayName) {
                                withAnimation(.easeInOut(duration: 0.14)) {
                                    store.columnWidth = preset.columnWidth
                                    store.saveConfig()
                                }
                            }
                            .buttonStyle(SeekerPillButtonStyle(theme: store.theme, active: isSelected))
                        }
                    }
                }
            }
        }
    }

    private var crispnessLabel: String {
        let pct = Int((inkCrispness * 100).rounded())
        if inkCrispness < 0.35 {
            return "\(pct)% — Soft Matte (gentlest low-contrast ink)"
        } else if inkCrispness > 0.65 {
            return "\(pct)% — Crisp Carta 1300 (deepest ink density)"
        } else {
            return "\(pct)% — Balanced Carta (calibrated e-paper contrast)"
        }
    }

    // MARK: - App Icon Picker (Diver-style, No Text in Logos)

    private var appIconTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            header("App Icon", subtitle: "Choose your text-free Seeker app icon — updates the Dock icon immediately.")

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                ForEach(AppIconVariant.allCases) { variant in
                    let isSelected = store.appIcon == variant
                    Button {
                        store.setAppIcon(variant)
                    } label: {
                        VStack(spacing: 10) {
                            if let url = variant.imageURL(), let img = NSImage(contentsOf: url) {
                                Image(nsImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 94, height: 94)
                            } else {
                                RoundedRectangle(cornerRadius: 20)
                                    .fill(store.theme.surface)
                                    .frame(width: 94, height: 94)
                            }

                            HStack(spacing: 5) {
                                Text(variant.name)
                                    .font(.callout.weight(.semibold))
                                    .foregroundStyle(store.theme.ink)
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(store.theme.accent)
                                }
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity)
                        .background(isSelected ? store.theme.selection : store.theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(isSelected ? store.theme.accent : store.theme.border, lineWidth: isSelected ? 2 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Keybinds & Config

    private let shortcuts: [(String, String)] = [
        ("⌘E", "Flip between Markdown Editor & E-Reader"),
        ("⌥⌘Z", "Toggle Zen E-Ink Mode (Editor & Reader)"),
        ("Esc", "Exit Zen E-Ink Mode"),
        ("⌘\\", "Toggle Left Sidebar (Editor or Reader)"),
        ("⌘N", "New Blank Note"),
        ("⌘S", "Save Current Note"),
        ("⌘⇧S", "Save Note As…"),
        ("⌘O", "Open Markdown File"),
        ("⌘⇧P", "Toggle Rendered Markdown Preview"),
        ("⌘B / ⌘I", "Bold (**text**) / Italic (*text*)"),
        ("⌘K", "Insert Markdown Link ([text](url))"),
        ("⌘↩", "Toggle Task Checkbox (- [ ] / - [x])"),
        ("Tab / ⇧Tab", "Indent / Outdent Bullet or Numbered List"),
        ("⌘L", "Go to E-Reader Library Grid"),
        ("⌘,", "Open Settings"),
        ("⌘⇧,", "Hot-Reload ~/.config/seeker/config"),
        ("← / →", "Previous / Next Chapter in Reader")
    ]

    private var keybindsTab: some View {
        VStack(alignment: .leading, spacing: 18) {
            header("Keybinds & Config", subtitle: "Ghostty-style config at ~/.config/seeker/config")

            HStack(spacing: 10) {
                Button {
                    store.saveConfig()
                    NSWorkspace.shared.open(SeekerConfig.configURL)
                } label: {
                    Label("Open Config File", systemImage: "doc.text")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(store.theme.accent)
                        .foregroundStyle(store.theme.accentForeground)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)

                Button {
                    store.reloadConfig()
                } label: {
                    Label("Hot-Reload (⌘⇧,)", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(store.theme.surface)
                        .foregroundStyle(store.theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    store.resetToDefaults()
                    paperMatte = 0.5
                    inkCrispness = 0.5
                    zenFocusDim = true
                } label: {
                    Text("Reset to Defaults")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(store.theme.inkMuted)
                }
                .buttonStyle(.plain)
            }

            settingsCard {
                ForEach(Array(shortcuts.enumerated()), id: \.offset) { idx, pair in
                    if idx > 0 {
                        Divider().overlay(store.theme.border.opacity(0.6))
                    }
                    HStack {
                        Text(pair.1)
                            .font(.callout)
                            .foregroundStyle(store.theme.ink)
                        Spacer()
                        Text(pair.0)
                            .font(.system(.caption, design: .monospaced).weight(.semibold))
                            .foregroundStyle(store.theme.ink)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(store.theme.paper)
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(store.theme.border, lineWidth: 1))
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func header(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(store.theme.ink)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(store.theme.inkMuted)
        }
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            content()
        }
        .padding(14)
        .background(store.theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(store.theme.border, lineWidth: 1))
    }

    private func settingRow<Control: View>(
        _ title: String,
        subtitle: String,
        @ViewBuilder control: () -> Control
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(store.theme.ink)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(store.theme.inkMuted)
            }
            Spacer()
            control()
        }
    }
}

private struct SeekerPillButtonStyle: ButtonStyle {
    let theme: SeekerTheme
    let active: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(active ? .semibold : .regular))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(active ? theme.accent : theme.paper)
            .foregroundStyle(active ? theme.accentForeground : theme.ink)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(active ? theme.accent : theme.border, lineWidth: 1))
    }
}
