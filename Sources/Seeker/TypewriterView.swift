import SwiftUI
import AppKit
import AVFoundation
import Combine

// MARK: - Typewriter & Terminal Machine Modes (3 Modes, Persisted via @AppStorage)

enum TypewriterMachineMode: String, CaseIterable, Identifiable {
    case classic1910s = "classic1910s"
    case retro1980s = "retro1980s"
    case amberTerminal = "amberTerminal"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .classic1910s: return "1910s Classic"
        case .retro1980s: return "1980s Cream"
        case .amberTerminal: return "Amber Terminal"
        }
    }

    var displayName: String {
        switch self {
        case .classic1910s: return "1910s Classic Black"
        case .retro1980s: return "1980s Retro Cream"
        case .amberTerminal: return "Amber CRT Terminal"
        }
    }

    var acousticSubtitle: String {
        switch self {
        case .classic1910s: return "Heavy cast-iron typebars & brass bell"
        case .retro1980s: return "Creamy gasket-mount thock"
        case .amberTerminal: return "Crisp clacky mechanical switches"
        }
    }

    var badgeText: String {
        switch self {
        case .classic1910s: return "SEEKER  NO. 5  ·  1914"
        case .retro1980s: return "SEEKER  WRITER  84"
        case .amberTerminal: return "SEEKER-TERM // AMBER-80"
        }
    }

    var deskColor: Color {
        switch self {
        case .classic1910s: return Color(hex: "#211913")
        case .retro1980s: return Color(hex: "#2A2C2F")
        case .amberTerminal: return Color(hex: "#0D0A06")
        }
    }

    var paperColor: Color {
        switch self {
        case .classic1910s: return Color(hex: "#F4ECD8")
        case .retro1980s: return Color(hex: "#F9F8F3")
        case .amberTerminal: return Color(hex: "#0D0A06")
        }
    }

    var swatchColor: Color {
        switch self {
        case .classic1910s: return Color(hex: "#18191C")
        case .retro1980s: return Color(hex: "#E5DFCF")
        case .amberTerminal: return Color(hex: "#FFB000")
        }
    }

    var asSeekerTheme: SeekerTheme {
        seekerTheme(ribbon: .black, phosphor: .falloutAmber)
    }

    func seekerTheme(ribbon: TypewriterRibbonColor, phosphor: TerminalPhosphorPreset) -> SeekerTheme {
        switch self {
        case .classic1910s:
            return SeekerTheme(
                id: "typewriter-classic1910s-\(ribbon.rawValue)",
                name: displayName,
                subtitle: "Typewriter",
                isDark: false,
                paperHex: "#F4ECD8",
                surfaceHex: "#EAE0CA",
                sidebarHex: "#DFD4BC",
                borderHex: "#C7B899",
                inkHex: ribbon.inkHex,
                inkMutedHex: "#6A5D4B",
                accentHex: ribbon == .red ? "#9B2C24" : "#9A6B32",
                selectionHex: ribbon == .red ? "#E8CFC8" : "#DDD0B4"
            )
        case .retro1980s:
            return SeekerTheme(
                id: "typewriter-retro1980s",
                name: displayName,
                subtitle: "Typewriter",
                isDark: false,
                paperHex: "#F9F8F3",
                surfaceHex: "#ECEBE4",
                sidebarHex: "#E3E1D8",
                borderHex: "#CCCAC0",
                inkHex: "#1D2024",
                inkMutedHex: "#5F6368",
                accentHex: "#D95D24",
                selectionHex: "#D8DEE6"
            )
        case .amberTerminal:
            return phosphor.asSeekerTheme
        }
    }
}

// MARK: - 1910s Bichrome Silk Ribbon Color (Black / Red)

enum TypewriterRibbonColor: String, CaseIterable, Identifiable {
    case black = "black"
    case red = "red"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .black: return "Carbon Black"
        case .red: return "Crimson Red"
        }
    }

    var shortTitle: String {
        switch self {
        case .black: return "BLK"
        case .red: return "RED"
        }
    }

    var inkHex: String {
        switch self {
        case .black: return "#1E1A15"
        case .red: return "#8E221D"
        }
    }

    var swatchColor: Color {
        switch self {
        case .black: return Color(hex: "#1E1A15")
        case .red: return Color(hex: "#A62620")
        }
    }
}

// MARK: - CRT Terminal Phosphor Presets (High Legibility, Low Eye Strain)

enum TerminalPhosphorPreset: String, CaseIterable, Identifiable {
    case falloutAmber = "falloutAmber"
    case p31Green = "p31Green"
    case p1PaperWhite = "p1PaperWhite"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .falloutAmber: return "Fallout Amber"
        case .p31Green: return "P31 Green"
        case .p1PaperWhite: return "P1 Paper-White"
        }
    }

    var shortTitle: String {
        switch self {
        case .falloutAmber: return "AMBER"
        case .p31Green: return "P31"
        case .p1PaperWhite: return "WHITE"
        }
    }

    var headerCode: String {
        switch self {
        case .falloutAmber: return "AMBER PHOSPHOR"
        case .p31Green: return "P31 GREEN PHOSPHOR"
        case .p1PaperWhite: return "P1 PAPER-WHITE"
        }
    }

    var bgHex: String {
        switch self {
        case .falloutAmber: return "#0D0A06"
        case .p31Green: return "#070D08"
        case .p1PaperWhite: return "#0D0E10"
        }
    }

    var inkHex: String {
        switch self {
        case .falloutAmber: return "#FFB000"
        case .p31Green: return "#4AF668"
        case .p1PaperWhite: return "#E8E6DC"
        }
    }

    var inkMutedHex: String {
        switch self {
        case .falloutAmber: return "#A86E1A"
        case .p31Green: return "#2F8C45"
        case .p1PaperWhite: return "#8E928C"
        }
    }

    var bgColor: Color { Color(hex: bgHex) }
    var inkColor: Color { Color(hex: inkHex) }
    var inkMutedColor: Color { Color(hex: inkMutedHex) }
    var nsInkColor: NSColor { NSColor(hex: inkHex) }

    var pillBgColor: Color {
        switch self {
        case .falloutAmber: return Color(hex: "#151008")
        case .p31Green: return Color(hex: "#0C150E")
        case .p1PaperWhite: return Color(hex: "#15171B")
        }
    }

    var bloomColors: [Color] {
        switch self {
        case .falloutAmber:
            return [
                Color(hex: "#211608").opacity(0.65),
                Color(hex: "#120D06").opacity(0.45),
                Color(hex: "#050402").opacity(0.95)
            ]
        case .p31Green:
            return [
                Color(hex: "#0D2212").opacity(0.62),
                Color(hex: "#08140B").opacity(0.45),
                Color(hex: "#030604").opacity(0.95)
            ]
        case .p1PaperWhite:
            return [
                Color(hex: "#1C1F24").opacity(0.58),
                Color(hex: "#111317").opacity(0.42),
                Color(hex: "#060708").opacity(0.95)
            ]
        }
    }

    var asSeekerTheme: SeekerTheme {
        switch self {
        case .falloutAmber:
            return SeekerTheme(
                id: "typewriter-terminal-\(rawValue)",
                name: displayName,
                subtitle: "Terminal",
                isDark: true,
                paperHex: "#0D0A06",
                surfaceHex: "#171109",
                sidebarHex: "#120D07",
                borderHex: "#4D3410",
                inkHex: "#FFB000",
                inkMutedHex: "#A86E1A",
                accentHex: "#FFB000",
                selectionHex: "#4A310B"
            )
        case .p31Green:
            return SeekerTheme(
                id: "typewriter-terminal-\(rawValue)",
                name: displayName,
                subtitle: "Terminal",
                isDark: true,
                paperHex: "#070D08",
                surfaceHex: "#0E1710",
                sidebarHex: "#0A120C",
                borderHex: "#1F4A28",
                inkHex: "#4AF668",
                inkMutedHex: "#2F8C45",
                accentHex: "#4AF668",
                selectionHex: "#173B20"
            )
        case .p1PaperWhite:
            return SeekerTheme(
                id: "typewriter-terminal-\(rawValue)",
                name: displayName,
                subtitle: "Terminal",
                isDark: true,
                paperHex: "#0D0E10",
                surfaceHex: "#17191C",
                sidebarHex: "#121417",
                borderHex: "#3C414A",
                inkHex: "#E8E6DC",
                inkMutedHex: "#8E928C",
                accentHex: "#E8E6DC",
                selectionHex: "#2F343D"
            )
        }
    }
}

// MARK: - Terminal Sprint Timer Modes

enum TerminalSprintMode: String, CaseIterable, Identifiable {
    case min5 = "5m"
    case min15 = "15m"
    case min25 = "25m"
    case stopwatch = "stopwatch"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .min5: return "5M"
        case .min15: return "15M"
        case .min25: return "25M"
        case .stopwatch: return "SW"
        }
    }

    var menuTitle: String {
        switch self {
        case .min5: return "5 min Sprint"
        case .min15: return "15 min Sprint"
        case .min25: return "25 min Sprint"
        case .stopwatch: return "Stopwatch"
        }
    }

    var targetSeconds: Int? {
        switch self {
        case .min5: return 5 * 60
        case .min15: return 15 * 60
        case .min25: return 25 * 60
        case .stopwatch: return nil
        }
    }
}

// MARK: - Procedural Biquad Filter (RBJ Audio EQ Cookbook)

private struct BiquadFilter {
    private var b0: Double = 1
    private var b1: Double = 0
    private var b2: Double = 0
    private var a1: Double = 0
    private var a2: Double = 0
    private var z1: Double = 0
    private var z2: Double = 0

    enum Kind {
        case lowpass(freq: Double, q: Double)
        case highpass(freq: Double, q: Double)
        case bandpass(freq: Double, q: Double)
        case peaking(freq: Double, q: Double, gainDB: Double)
    }

    init(_ kind: Kind, sampleRate: Double) {
        let clampedRate = max(sampleRate, 8000.0)
        switch kind {
        case let .lowpass(freq, q):
            let w0 = 2.0 * .pi * min(max(freq, 20.0), clampedRate * 0.45) / clampedRate
            let alpha = sin(w0) / (2.0 * max(q, 0.1))
            let cosW0 = cos(w0)
            let a0 = 1.0 + alpha
            b0 = ((1.0 - cosW0) * 0.5) / a0
            b1 = (1.0 - cosW0) / a0
            b2 = ((1.0 - cosW0) * 0.5) / a0
            a1 = (-2.0 * cosW0) / a0
            a2 = (1.0 - alpha) / a0

        case let .highpass(freq, q):
            let w0 = 2.0 * .pi * min(max(freq, 20.0), clampedRate * 0.45) / clampedRate
            let alpha = sin(w0) / (2.0 * max(q, 0.1))
            let cosW0 = cos(w0)
            let a0 = 1.0 + alpha
            b0 = ((1.0 + cosW0) * 0.5) / a0
            b1 = -(1.0 + cosW0) / a0
            b2 = ((1.0 + cosW0) * 0.5) / a0
            a1 = (-2.0 * cosW0) / a0
            a2 = (1.0 - alpha) / a0

        case let .bandpass(freq, q):
            let w0 = 2.0 * .pi * min(max(freq, 20.0), clampedRate * 0.45) / clampedRate
            let alpha = sin(w0) / (2.0 * max(q, 0.1))
            let cosW0 = cos(w0)
            let a0 = 1.0 + alpha
            b0 = alpha / a0
            b1 = 0.0
            b2 = -alpha / a0
            a1 = (-2.0 * cosW0) / a0
            a2 = (1.0 - alpha) / a0

        case let .peaking(freq, q, gainDB):
            let w0 = 2.0 * .pi * min(max(freq, 20.0), clampedRate * 0.45) / clampedRate
            let A = pow(10.0, gainDB / 40.0)
            let alpha = sin(w0) / (2.0 * max(q, 0.1))
            let cosW0 = cos(w0)
            let a0 = 1.0 + alpha / A
            b0 = (1.0 + alpha * A) / a0
            b1 = (-2.0 * cosW0) / a0
            b2 = (1.0 - alpha * A) / a0
            a1 = (-2.0 * cosW0) / a0
            a2 = (1.0 - alpha / A) / a0
        }
    }

    mutating func process(_ x: Double) -> Double {
        let y = b0 * x + z1
        z1 = b1 * x - a1 * y + z2
        z2 = b2 * x - a2 * y
        return y
    }
}

private struct FastRNG {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    mutating func nextSigned() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        let val = Int64(bitPattern: state) >> 33
        return Double(val) / Double(Int32.max)
    }
}

// MARK: - Procedural Mechanical Typewriter & Keyboard Sound Engine (AVAudioEngine)

enum PageTurnSoundProfile {
    case book
    case heirloomBible
}

final class TypewriterSoundEngine {
    static let shared = TypewriterSoundEngine()

    private struct ModeSoundBank {
        let keys: [AVAudioPCMBuffer]
        let spacebars: [AVAudioPCMBuffer]
        let backspaces: [AVAudioPCMBuffer]
        let enter: AVAudioPCMBuffer
        let bell: AVAudioPCMBuffer
    }

    private let engine = AVAudioEngine()
    private let submixer = AVAudioMixerNode()
    private let playerPool: [AVAudioPlayerNode]
    private var poolIndex = 0
    private var lastKeyIndex = -1
    private let format: AVAudioFormat
    private let audioQueue = DispatchQueue(label: "com.seeker.typewriter.audio", qos: .userInteractive)

    private let classicBank: ModeSoundBank
    private let retroBank: ModeSoundBank
    private let terminalBank: ModeSoundBank
    private let ribbonSwitchBuffer: AVAudioPCMBuffer
    private let bookPageTurnBuffers: [AVAudioPCMBuffer]
    private let biblePageTurnBuffers: [AVAudioPCMBuffer]

    private var isStarted = false

    private init() {
        let sampleRate = 44100.0
        let fmt = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        self.format = fmt

        engine.attach(submixer)
        submixer.outputVolume = 1.0
        engine.connect(submixer, to: engine.mainMixerNode, format: fmt)

        // 12-voice stereo pool so rapid 120+ WPM typing overlaps cleanly without voice stealing or clicks
        var nodes: [AVAudioPlayerNode] = []
        for _ in 0..<12 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: submixer, format: fmt)
            nodes.append(node)
        }
        self.playerPool = nodes

        self.classicBank = Self.buildClassic1910sBank(format: fmt)
        self.retroBank = Self.buildRetro1980sCreamyBank(format: fmt)
        self.terminalBank = Self.buildAmberTerminalClackyBank(format: fmt)
        self.ribbonSwitchBuffer = Self.makeRibbonSwitchSound(format: fmt)
        self.bookPageTurnBuffers = [
            Self.makePaperPageTurnSound(format: fmt, profile: .book, pitch: 0.97, seed: 0xB00C_0001),
            Self.makePaperPageTurnSound(format: fmt, profile: .book, pitch: 1.04, seed: 0xB00C_0002)
        ]
        self.biblePageTurnBuffers = [
            Self.makePaperPageTurnSound(format: fmt, profile: .heirloomBible, pitch: 0.96, seed: 0xB1B1_0001),
            Self.makePaperPageTurnSound(format: fmt, profile: .heirloomBible, pitch: 1.03, seed: 0xB1B1_0002)
        ]
    }

    private func ensureStartedLocked() {
        if isStarted && engine.isRunning { return }
        do {
            try engine.start()
            isStarted = true
        } catch {
            isStarted = false
        }
    }

    private func playLocked(_ buffer: AVAudioPCMBuffer, volume: Float, pan: Float = 0.0) {
        ensureStartedLocked()
        guard isStarted else { return }

        let node = playerPool[poolIndex]
        poolIndex = (poolIndex + 1) % playerPool.count
        node.volume = volume
        node.pan = max(-0.45, min(0.45, pan))
        node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !node.isPlaying {
            node.play()
        }
    }

    private func bank(for mode: TypewriterMachineMode) -> ModeSoundBank {
        switch mode {
        case .classic1910s: return classicBank
        case .retro1980s: return retroBank
        case .amberTerminal: return terminalBank
        }
    }

    func playKeystroke(key: String, mode: TypewriterMachineMode, volume: Double, columnRatio: Double = 0.5) {
        let clampedVol = Float(min(max(volume, 0.05), 1.0))
        // Subtle natural stereo width: follows keybed/carriage gently
        let basePan = Float((columnRatio - 0.5) * (mode == .classic1910s ? 0.34 : 0.22))

        audioQueue.async { [weak self] in
            guard let self else { return }
            let bank = self.bank(for: mode)
            let jitter = Float.random(in: 0.92...1.06)

            if key == " " {
                let buf = bank.spacebars[Int.random(in: 0..<bank.spacebars.count)]
                self.playLocked(buf, volume: min(1.0, clampedVol * 1.0 * jitter), pan: basePan * 0.4)
            } else if key == "⌫" {
                let buf = bank.backspaces[Int.random(in: 0..<bank.backspaces.count)]
                self.playLocked(buf, volume: min(1.0, clampedVol * 0.94 * jitter), pan: min(0.32, basePan + 0.14))
            } else {
                var idx = Int.random(in: 0..<bank.keys.count)
                if idx == self.lastKeyIndex && bank.keys.count > 1 {
                    idx = (idx + 1 + Int.random(in: 0..<(bank.keys.count - 1))) % bank.keys.count
                }
                self.lastKeyIndex = idx
                let panJitter = Float.random(in: -0.08...0.08)
                self.playLocked(bank.keys[idx], volume: min(1.0, clampedVol * 0.96 * jitter), pan: basePan + panJitter)
            }
        }
    }

    func playBell(mode: TypewriterMachineMode, volume: Double) {
        let clampedVol = Float(min(max(volume, 0.05), 1.0))
        audioQueue.async { [weak self] in
            guard let self else { return }
            let bank = self.bank(for: mode)
            let level: Float = mode == .amberTerminal ? 0.48 : (mode == .retro1980s ? 0.55 : 0.82)
            self.playLocked(bank.bell, volume: clampedVol * level, pan: mode == .classic1910s ? 0.16 : 0.0)
        }
    }

    func playCarriageReturn(mode: TypewriterMachineMode, volume: Double) {
        let clampedVol = Float(min(max(volume, 0.05), 1.0))
        audioQueue.async { [weak self] in
            guard let self else { return }
            let bank = self.bank(for: mode)
            switch mode {
            case .classic1910s:
                // Heavy geared carriage return zip + stop clunk
                self.playLocked(bank.enter, volume: clampedVol * 0.90, pan: -0.10)
            case .retro1980s:
                // Deep creamy stabilized Enter + subtle motorized platen advance
                self.playLocked(bank.enter, volume: clampedVol * 0.90, pan: 0.10)
            case .amberTerminal:
                // Crisp authoritative clacky Enter key
                self.playLocked(bank.enter, volume: clampedVol * 0.90, pan: 0.12)
            }
        }
    }

    func playRibbonSwitch(volume: Double) {
        let clampedVol = Float(min(max(volume, 0.05), 1.0))
        audioQueue.async { [weak self] in
            guard let self else { return }
            self.playLocked(self.ribbonSwitchBuffer, volume: clampedVol * 0.86, pan: 0.22)
        }
    }

    func playPageTurn(profile: PageTurnSoundProfile, volume: Double, forward: Bool = true) {
        let clampedVol = Float(min(max(volume, 0.05), 1.0))
        audioQueue.async { [weak self] in
            guard let self else { return }
            let bank = profile == .heirloomBible ? self.biblePageTurnBuffers : self.bookPageTurnBuffers
            let buf = bank[Int.random(in: 0..<bank.count)]
            let jitter = Float.random(in: 0.94...1.05)
            let pan: Float = forward ? 0.14 : -0.14
            self.playLocked(buf, volume: min(1.0, clampedVol * (profile == .heirloomBible ? 0.92 : 0.82) * jitter), pan: pan)
        }
    }

    func playTestSample(mode: TypewriterMachineMode, volume: Double) {
        let clampedVol = Float(min(max(volume, 0.05), 1.0))
        audioQueue.async { [weak self] in
            guard let self else { return }
            let bank = self.bank(for: mode)
            switch mode {
            case .classic1910s:
                self.playLocked(bank.bell, volume: clampedVol * 0.78, pan: 0.14)
                self.audioQueue.asyncAfter(deadline: .now() + 0.14) { [weak self] in
                    guard let self else { return }
                    self.playLocked(bank.enter, volume: clampedVol * 0.88, pan: -0.08)
                }
            case .retro1980s:
                self.playLocked(bank.keys[0], volume: clampedVol * 0.88, pan: -0.1)
                self.audioQueue.asyncAfter(deadline: .now() + 0.085) { [weak self] in
                    guard let self else { return }
                    self.playLocked(bank.keys[3], volume: clampedVol * 0.88, pan: 0.05)
                }
                self.audioQueue.asyncAfter(deadline: .now() + 0.175) { [weak self] in
                    guard let self else { return }
                    self.playLocked(bank.spacebars[0], volume: clampedVol * 0.92, pan: 0.0)
                }
            case .amberTerminal:
                self.playLocked(bank.keys[1], volume: clampedVol * 0.88, pan: -0.08)
                self.audioQueue.asyncAfter(deadline: .now() + 0.075) { [weak self] in
                    guard let self else { return }
                    self.playLocked(bank.keys[5], volume: clampedVol * 0.88, pan: 0.08)
                }
                self.audioQueue.asyncAfter(deadline: .now() + 0.16) { [weak self] in
                    guard let self else { return }
                    self.playLocked(bank.enter, volume: clampedVol * 0.9, pan: 0.10)
                }
                self.audioQueue.asyncAfter(deadline: .now() + 0.24) { [weak self] in
                    guard let self else { return }
                    self.playLocked(bank.bell, volume: clampedVol * 0.45, pan: 0.0)
                }
            }
        }
    }

    // MARK: - Stereo Buffer Utility (Soft-Clipped + Micro-Declick Edges)

    private static func makeStereoBuffer(
        format: AVAudioFormat,
        duration: Double,
        stereoSpread: Double = 0.0,
        render: (Int, Double, Double) -> (Double, Double)
    ) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        let count = max(1, Int(sr * duration))
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = AVAudioFrameCount(count)
        guard let chL = buffer.floatChannelData?[0], let chR = buffer.floatChannelData?[1] else {
            return buffer
        }

        let fadeOutStart = max(0, count - Int(sr * 0.004))
        for i in 0..<count {
            let t = Double(i) / sr
            var (l, r) = render(i, t, sr)
            if stereoSpread > 0 {
                let mid = (l + r) * 0.5
                let side = (l - r) * 0.5 * (1.0 + stereoSpread)
                l = mid + side
                r = mid - side
            }
            // Tiny 4ms fade-out tail prevents any end-of-buffer DC click
            if i >= fadeOutStart {
                let fade = Double(count - i) / Double(max(1, count - fadeOutStart))
                l *= fade
                r *= fade
            }
            // Smooth tanh soft-saturation keeps bold transients punchy and clip-free
            chL[i] = Float(tanh(l * 1.38) * 0.96)
            chR[i] = Float(tanh(r * 1.38) * 0.96)
        }
        return buffer
    }

    // MARK: - 1. 1910s Classic Black (Heavy Antique Cast-Iron Typewriter)

    private static func buildClassic1910sBank(format: AVAudioFormat) -> ModeSoundBank {
        let pitchVariants: [Double] = [0.91, 0.94, 0.97, 1.0, 1.03, 1.06, 1.09, 1.13]
        let keys = pitchVariants.enumerated().map { idx, pitch in
            makeClassic1910sKey(format: format, pitch: pitch, seed: UInt64(104729 + idx * 7919))
        }
        let spacebars = [0.97, 1.03].enumerated().map { idx, pitch in
            makeClassic1910sSpacebar(format: format, pitch: pitch, seed: UInt64(424242 + idx * 3571))
        }
        let backspaces = [0.96, 1.04].enumerated().map { idx, pitch in
            makeClassic1910sBackspace(format: format, pitch: pitch, seed: UInt64(98765 + idx * 2903))
        }
        let enter = makeClassic1910sCarriageReturn(format: format)
        let bell = makeClassic1910sBrassBell(format: format)
        return ModeSoundBank(keys: keys, spacebars: spacebars, backspaces: backspaces, enter: enter, bell: bell)
    }

    private static func makeClassic1910sKey(format: AVAudioFormat, pitch: Double, seed: UInt64) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: seed)
        var linkageHP = BiquadFilter(.highpass(freq: 3100 * pitch, q: 0.9), sampleRate: sr)
        var strikeBP = BiquadFilter(.bandpass(freq: 1950 * pitch, q: 2.2), sampleRate: sr)
        var platenLP = BiquadFilter(.lowpass(freq: 420 * pitch, q: 1.1), sampleRate: sr)
        var rattleBP = BiquadFilter(.bandpass(freq: 2700 * pitch, q: 3.1), sampleRate: sr)

        let strikeDelay = 0.0032
        let rattleDelay = 0.0175 + (pitch - 1.0) * 0.012
        var phaseBody = 0.0

        return makeStereoBuffer(format: format, duration: 0.068) { _, t, rate in
            let n1 = rng.nextSigned()
            let n2 = rng.nextSigned()

            // Layer 1: Initial key-lever & escapement engagement click (0-6ms)
            let linkageEnv = exp(-t * 480.0)
            let linkage = linkageHP.process(n1) * linkageEnv * 0.55

            // Layer 2: Steel typebar striking rubber platen (starts ~3.2ms)
            let st = max(0.0, t - strikeDelay)
            let strikeActive = t >= strikeDelay ? 1.0 : 0.0
            let strikeAttack = min(1.0, st / 0.0006)
            let strikeEnv = exp(-st * 210.0) * strikeAttack * strikeActive
            let steelRing = (
                sin(2.0 * .pi * 2240.0 * pitch * st) * 0.24 +
                sin(2.0 * .pi * 3580.0 * pitch * st) * 0.15 +
                sin(2.0 * .pi * 5120.0 * pitch * st) * 0.08
            ) * exp(-st * 290.0) * strikeActive
            let strike = (strikeBP.process(n1) * 1.45 + steelRing) * strikeEnv * 0.72

            // Layer 3: Deep resonant cast-iron chassis & rubber platen thock (105–185 Hz pitch drop)
            let bodyFreq = (178.0 - 62.0 * min(1.0, st / 0.018)) * pitch
            phaseBody += 2.0 * .pi * bodyFreq / rate
            let bodyEnv = exp(-st * 78.0) * min(1.0, st / 0.0010) * strikeActive
            let body = (sin(phaseBody) * 0.78 + sin(phaseBody * 2.0) * 0.24 + platenLP.process(n2) * 0.76) * bodyEnv * 0.98

            // Layer 4: Delayed escapement tooth & crisp key-up return rattle (~18ms)
            let rt = max(0.0, t - rattleDelay)
            let rattleActive = t >= rattleDelay ? 1.0 : 0.0
            let rattleEnv = exp(-rt * 210.0) * min(1.0, rt / 0.0007) * rattleActive
            let rattle = (rattleBP.process(n2) * 1.25 + sin(2.0 * .pi * 1540.0 * pitch * rt) * 0.25) * rattleEnv * 0.42

            let mono = linkage + strike + body + rattle
            return (mono, mono * 0.96 + rattle * 0.12)
        }
    }

    private static func makeClassic1910sSpacebar(format: AVAudioFormat, pitch: Double, seed: UInt64) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: seed)
        var bodyLP = BiquadFilter(.lowpass(freq: 340 * pitch, q: 1.0), sampleRate: sr)
        var springBP = BiquadFilter(.bandpass(freq: 1450 * pitch, q: 2.8), sampleRate: sr)
        var escBP = BiquadFilter(.bandpass(freq: 2600 * pitch, q: 3.0), sampleRate: sr)
        var phase = 0.0

        return makeStereoBuffer(format: format, duration: 0.088) { _, t, rate in
            let n = rng.nextSigned()
            let freq = (132.0 - 34.0 * min(1.0, t / 0.025)) * pitch
            phase += 2.0 * .pi * freq / rate

            let thudEnv = exp(-t * 68.0) * min(1.0, t / 0.0015)
            let thud = (sin(phase) * 0.65 + sin(phase * 2.05) * 0.22 + bodyLP.process(n) * 0.65) * thudEnv * 0.82

            let springEnv = exp(-t * 155.0)
            let spring = springBP.process(n) * springEnv * 0.42

            // Escapement advance click ~18ms after bar bottom-out
            let et = max(0.0, t - 0.018)
            let esc = t > 0.018 ? escBP.process(n) * exp(-et * 260.0) * 0.46 : 0.0

            let l = thud + spring * 0.9 + esc * 1.1
            let r = thud + spring * 1.1 + esc * 0.9
            return (l, r)
        }
    }

    private static func makeClassic1910sBackspace(format: AVAudioFormat, pitch: Double, seed: UInt64) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: seed)
        var pawlBP = BiquadFilter(.bandpass(freq: 2350 * pitch, q: 2.6), sampleRate: sr)
        var knockLP = BiquadFilter(.lowpass(freq: 460 * pitch, q: 1.2), sampleRate: sr)

        return makeStereoBuffer(format: format, duration: 0.052) { _, t, _ in
            let n = rng.nextSigned()
            // Double mechanical pawl reverse click (0ms and 10ms)
            let click1 = pawlBP.process(n) * exp(-t * 320.0) * 0.72
            let t2 = max(0.0, t - 0.0105)
            let click2 = t > 0.0105 ? (pawlBP.process(n) * 0.9 + sin(2.0 * .pi * 1720.0 * pitch * t2) * 0.25) * exp(-t2 * 280.0) * 0.62 : 0.0
            let knock = (sin(2.0 * .pi * 290.0 * pitch * t) * 0.4 + knockLP.process(n) * 0.4) * exp(-t * 120.0) * 0.55
            let s = click1 + click2 + knock
            return (s, s)
        }
    }

    private static func makeClassic1910sBrassBell(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: 0xBEE1_1914)
        var strikerHP = BiquadFilter(.highpass(freq: 3800, q: 1.0), sampleRate: sr)

        // Authentic struck brass bell: fundamental + slightly detuned beating pair + inharmonic partials
        let f0 = 2410.0
        return makeStereoBuffer(format: format, duration: 0.96, stereoSpread: 0.15) { _, t, _ in
            let attack = min(1.0, t / 0.0018)
            let hammer = strikerHP.process(rng.nextSigned()) * exp(-t * 580.0) * 0.45

            let p1a = sin(2.0 * .pi * f0 * t) * exp(-t * 4.4) * 0.42
            let p1b = sin(2.0 * .pi * (f0 + 4.2) * t + 0.3) * exp(-t * 4.8) * 0.24
            let p2 = sin(2.0 * .pi * (f0 * 2.018) * t) * exp(-t * 7.8) * 0.22
            let p3 = sin(2.0 * .pi * (f0 * 2.964) * t) * exp(-t * 12.2) * 0.11
            let p4 = sin(2.0 * .pi * (f0 * 4.17) * t) * exp(-t * 18.5) * 0.055

            let bellL = (p1a + p1b * 0.92 + p2 + p3 * 0.85 + p4) * attack + hammer
            let bellR = (p1a * 0.94 + p1b + p2 * 0.92 + p3 + p4 * 0.9) * attack + hammer * 0.85
            return (bellL * 0.88, bellR * 0.88)
        }
    }

    private static func makeClassic1910sCarriageReturn(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: 13371914)
        var leverBP = BiquadFilter(.bandpass(freq: 2100, q: 2.2), sampleRate: sr)
        var gearBP = BiquadFilter(.bandpass(freq: 2450, q: 3.4), sampleRate: sr)
        var railBP = BiquadFilter(.bandpass(freq: 820, q: 1.5), sampleRate: sr)
        var stopLP = BiquadFilter(.lowpass(freq: 360, q: 1.1), sampleRate: sr)
        var stopPhase = 0.0

        // Precompute 17 uneven mechanical ratchet gear teeth between 22ms and 248ms
        let toothTimes: [Double] = (0..<17).map { i in
            let norm = Double(i) / 16.0
            // Slight ease-in/out cadence like a hand throwing the carriage lever
            let curved = pow(norm, 0.92)
            return 0.022 + curved * 0.226
        }

        return makeStereoBuffer(format: format, duration: 0.34) { _, t, rate in
            let n1 = rng.nextSigned()
            let n2 = rng.nextSigned()

            // 1. Initial lever throw click (0-18ms)
            let lever = (leverBP.process(n1) * 1.1 + sin(2.0 * .pi * 920.0 * t) * 0.25) * exp(-t * 210.0) * 0.52

            // 2. Geared escapement ratchet zip + sliding steel rail friction
            var toothEnv = 0.0
            for tt in toothTimes {
                let dt = t - tt
                if dt >= 0 && dt < 0.014 {
                    toothEnv += exp(-dt * 420.0)
                }
            }
            let railEnv = (t > 0.018 && t < 0.265) ? sin(.pi * (t - 0.018) / 0.247) : 0.0
            let ratchet = gearBP.process(n1) * min(1.3, toothEnv) * 0.62
            let railSlide = railBP.process(n2) * railEnv * 0.28

            // 3. Heavy cast-iron carriage stop clunk at 258ms
            let stopStart = 0.258
            var stopClunk = 0.0
            if t >= stopStart {
                let st = t - stopStart
                let freq = 148.0 - 38.0 * min(1.0, st / 0.022)
                stopPhase += 2.0 * .pi * freq / rate
                let env = exp(-st * 72.0) * min(1.0, st / 0.0012)
                let latch = sin(2.0 * .pi * 1180.0 * st) * exp(-st * 240.0) * 0.24
                stopClunk = (sin(stopPhase) * 0.65 + stopLP.process(n2) * 0.62 + latch) * env * 0.88
            }

            // Slight left-to-right stereo sweep as carriage glides back
            let panSweep = max(0.0, min(1.0, (t - 0.02) / 0.24))
            let l = lever * 0.9 + (ratchet + railSlide) * (1.12 - panSweep * 0.24) + stopClunk * 1.05
            let r = lever * 1.1 + (ratchet + railSlide) * (0.88 + panSweep * 0.24) + stopClunk * 0.95
            return (l, r)
        }
    }

    // MARK: - 2. 1980s Retro Cream (High-End Modern Creamy/Marbly Gasket-Mount Keyboard)

    private static func buildRetro1980sCreamyBank(format: AVAudioFormat) -> ModeSoundBank {
        let pitchVariants: [Double] = [0.92, 0.95, 0.98, 1.0, 1.02, 1.05, 1.08, 1.11]
        let keys = pitchVariants.enumerated().map { idx, pitch in
            makeCreamyKey(format: format, pitch: pitch, seed: UInt64(84001 + idx * 5381))
        }
        let spacebars = [0.98, 1.02].enumerated().map { idx, pitch in
            makeCreamySpacebar(format: format, pitch: pitch, seed: UInt64(84901 + idx * 1997))
        }
        let backspaces = [0.97, 1.03].enumerated().map { idx, pitch in
            makeCreamyBackspace(format: format, pitch: pitch, seed: UInt64(84701 + idx * 1777))
        }
        let enter = makeCreamyEnterWithPaperAdvance(format: format)
        let bell = makeRetroElectronicChime(format: format)
        return ModeSoundBank(keys: keys, spacebars: spacebars, backspaces: backspaces, enter: enter, bell: bell)
    }

    private static func makeCreamyKey(format: AVAudioFormat, pitch: Double, seed: UInt64) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: seed)
        // Warm damped gasket-mount filters: smooth low-mid thock + marbly PE-foam mid pop, zero harsh fizz
        var thockLP = BiquadFilter(.lowpass(freq: 620 * pitch, q: 1.35), sampleRate: sr)
        var marbleBP = BiquadFilter(.bandpass(freq: 1020 * pitch, q: 3.4), sampleRate: sr)
        var upstrokeBP = BiquadFilter(.bandpass(freq: 1620 * pitch, q: 2.6), sampleRate: sr)
        var bodyPhase = 0.0

        let upstrokeDelay = 0.026 + (pitch - 1.0) * 0.015

        return makeStereoBuffer(format: format, duration: 0.056) { _, t, rate in
            let n1 = rng.nextSigned()
            let n2 = rng.nextSigned()

            // 1. Deep Klack-style gasket-mount bottom-out thock (185 → 112 Hz pitch drop + warm housing resonance)
            let bodyFreq = (188.0 - 72.0 * min(1.0, t / 0.016)) * pitch
            bodyPhase += 2.0 * .pi * bodyFreq / rate
            let thockAttack = min(1.0, t / 0.0009)
            let thockEnv = exp(-t * 95.0) * thockAttack
            let warmResonance = sin(bodyPhase) * 0.80 + sin(bodyPhase * 2.02) * 0.30
            let thock = (warmResonance + thockLP.process(n1) * 0.88) * thockEnv * 1.06

            // 2. Punchy mid-range bottom-out transient + marbly PE-foam pop (~1050 Hz)
            let popEnv = exp(-t * 230.0) * min(1.0, t / 0.0006)
            let marblePop = (marbleBP.process(n1) * 1.85 + sin(2.0 * .pi * 1020.0 * pitch * t) * 0.24) * popEnv * 0.74

            // 3. Tactile lubed top-out / key-up click (~26ms later)
            let ut = max(0.0, t - upstrokeDelay)
            let upstroke = t >= upstrokeDelay
                ? (upstrokeBP.process(n2) * 1.15 + sin(2.0 * .pi * 1580.0 * pitch * ut) * 0.18) * exp(-ut * 255.0) * 0.30
                : 0.0

            let s = thock + marblePop + upstroke
            return (s, s)
        }
    }

    private static func makeCreamySpacebar(format: AVAudioFormat, pitch: Double, seed: UInt64) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: seed)
        var bodyLP = BiquadFilter(.lowpass(freq: 480 * pitch, q: 1.4), sampleRate: sr)
        var hollowBP = BiquadFilter(.bandpass(freq: 740 * pitch, q: 3.6), sampleRate: sr)
        var upBP = BiquadFilter(.bandpass(freq: 1320 * pitch, q: 2.5), sampleRate: sr)
        var phase = 0.0

        return makeStereoBuffer(format: format, duration: 0.076) { _, t, rate in
            let n = rng.nextSigned()
            // Tuned heavy stabilizer spacebar: deep 155 → 98 Hz PBT thud + wide body resonance
            let freq = (158.0 - 58.0 * min(1.0, t / 0.022)) * pitch
            phase += 2.0 * .pi * freq / rate

            let env = exp(-t * 72.0) * min(1.0, t / 0.0014)
            let thump = (sin(phase) * 0.84 + sin(phase * 2.02) * 0.34 + bodyLP.process(n) * 0.84) * env * 1.08
            let hollow = hollowBP.process(n) * exp(-t * 165.0) * 0.68
            let ut = max(0.0, t - 0.036)
            let up = t > 0.036 ? upBP.process(n) * exp(-ut * 230.0) * 0.28 : 0.0

            let s = thump + hollow + up
            return (s, s)
        }
    }

    private static func makeCreamyBackspace(format: AVAudioFormat, pitch: Double, seed: UInt64) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: seed)
        var bodyLP = BiquadFilter(.lowpass(freq: 540 * pitch, q: 1.3), sampleRate: sr)
        var marbleBP = BiquadFilter(.bandpass(freq: 890 * pitch, q: 3.2), sampleRate: sr)
        var phase = 0.0

        return makeStereoBuffer(format: format, duration: 0.058) { _, t, rate in
            let n = rng.nextSigned()
            let freq = (248.0 - 54.0 * min(1.0, t / 0.018)) * pitch
            phase += 2.0 * .pi * freq / rate
            let env = exp(-t * 102.0) * min(1.0, t / 0.0015)
            let thock = (sin(phase) * 0.62 + bodyLP.process(n) * 0.68) * env * 0.85
            let pop = marbleBP.process(n) * exp(-t * 215.0) * 0.54
            let s = thock + pop
            return (s, s)
        }
    }

    private static func makeCreamyEnterWithPaperAdvance(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: 848484)
        var bodyLP = BiquadFilter(.lowpass(freq: 520, q: 1.4), sampleRate: sr)
        var marbleBP = BiquadFilter(.bandpass(freq: 860, q: 3.4), sampleRate: sr)
        var rollerBP = BiquadFilter(.bandpass(freq: 420, q: 2.2), sampleRate: sr)
        var phase = 0.0

        return makeStereoBuffer(format: format, duration: 0.145) { _, t, rate in
            let n1 = rng.nextSigned()
            let n2 = rng.nextSigned()

            // Deep stabilized Enter thock
            let freq = 225.0 - 52.0 * min(1.0, t / 0.020)
            phase += 2.0 * .pi * freq / rate
            let env = exp(-t * 92.0) * min(1.0, t / 0.0016)
            let enterThock = (sin(phase) * 0.64 + sin(phase * 1.98) * 0.24 + bodyLP.process(n1) * 0.72) * env * 0.88
            let pop = marbleBP.process(n1) * exp(-t * 200.0) * 0.55

            // Smooth motorized platen paper-advance whirr (25ms - 135ms)
            var roller = 0.0
            if t > 0.025 && t < 0.135 {
                let rt = (t - 0.025) / 0.110
                let rEnv = sin(.pi * rt)
                let motor = sin(2.0 * .pi * 210.0 * t) * 0.22 + sin(2.0 * .pi * 420.0 * t) * 0.10
                roller = (rollerBP.process(n2) * 0.48 + motor) * rEnv * 0.22
            }

            let s = enterThock + pop + roller
            return (s, s)
        }
    }

    private static func makeRetroElectronicChime(format: AVAudioFormat) -> AVAudioPCMBuffer {
        return makeStereoBuffer(format: format, duration: 0.28) { _, t, _ in
            let attack = min(1.0, t / 0.006)
            let env = exp(-t * 14.5) * attack
            let tone = sin(2.0 * .pi * 1318.5 * t) * 0.52 + sin(2.0 * .pi * 2637.0 * t) * 0.12 * exp(-t * 24.0)
            let s = tone * env * 0.62
            return (s, s)
        }
    }

    // MARK: - 3. Amber CRT Terminal (Bold IBM Model M Buckling-Spring Mechanical Clack)

    private static func buildAmberTerminalClackyBank(format: AVAudioFormat) -> ModeSoundBank {
        let pitchVariants: [Double] = [0.92, 0.95, 0.98, 1.0, 1.025, 1.055, 1.085, 1.12]
        let keys = pitchVariants.enumerated().map { idx, pitch in
            makeClackyKey(format: format, pitch: pitch, seed: UInt64(77001 + idx * 6151))
        }
        let spacebars = [0.96, 1.04].enumerated().map { idx, pitch in
            makeClackySpacebar(format: format, pitch: pitch, seed: UInt64(77901 + idx * 2311))
        }
        let backspaces = [0.96, 1.04].enumerated().map { idx, pitch in
            makeClackyBackspace(format: format, pitch: pitch, seed: UInt64(77701 + idx * 1847))
        }
        let enter = makeClackyEnter(format: format)
        let bell = makeTerminalAmberPip(format: format)
        return ModeSoundBank(keys: keys, spacebars: spacebars, backspaces: backspaces, enter: enter, bell: bell)
    }

    private static func makeClackyKey(format: AVAudioFormat, pitch: Double, seed: UInt64) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: seed)
        // Bold IBM Model M buckling-spring synthesis:
        // crisp 3.2–5.2 kHz switch click + punchy 1.5 kHz keycap clack + deep 165→110 Hz steel backplate thock + crisp key-up
        var clickHP = BiquadFilter(.bandpass(freq: 3850 * pitch, q: 1.7), sampleRate: sr)
        var clackBP = BiquadFilter(.bandpass(freq: 1580 * pitch, q: 2.6), sampleRate: sr)
        var plateLP = BiquadFilter(.lowpass(freq: 460 * pitch, q: 1.2), sampleRate: sr)
        var topOutBP = BiquadFilter(.bandpass(freq: 3100 * pitch, q: 2.4), sampleRate: sr)
        var bodyPhase = 0.0

        let topOutDelay = 0.022 + (pitch - 1.0) * 0.012

        return makeStereoBuffer(format: format, duration: 0.056) { _, t, rate in
            let n1 = rng.nextSigned()
            let n2 = rng.nextSigned()

            // 1. Crisp 3.2–5.2 kHz buckling-spring snap + subtle metallic spring ping
            let snapEnv = exp(-t * 360.0) * min(1.0, t / 0.00028)
            let springPing = (
                sin(2.0 * .pi * 3420.0 * pitch * t) * 0.26 +
                sin(2.0 * .pi * 5140.0 * pitch * t) * 0.14
            ) * exp(-t * 240.0)
            let snap = (clickHP.process(n1) * 1.95 + springPing) * snapEnv * 0.96

            // 2. Punchy mid-range PBT keycap bottom-out clack
            let clackEnv = exp(-t * 165.0) * min(1.0, t / 0.0005)
            let housingTone = sin(2.0 * .pi * 1380.0 * pitch * t) * 0.30 + sin(2.0 * .pi * 2340.0 * pitch * t) * 0.18
            let clack = (clackBP.process(n1) * 1.85 + housingTone) * clackEnv * 0.88

            // 3. Deep 168 → 112 Hz heavy steel backplate resonant thock (gives bold Klack weight)
            let bodyFreq = (168.0 - 56.0 * min(1.0, t / 0.015)) * pitch
            bodyPhase += 2.0 * .pi * bodyFreq / rate
            let bodyEnv = exp(-t * 96.0) * min(1.0, t / 0.0008)
            let body = (sin(bodyPhase) * 0.76 + plateLP.process(n2) * 0.72) * bodyEnv * 0.92

            // 4. Snappy key-up release click (~22ms)
            let ut = max(0.0, t - topOutDelay)
            let topOut = t >= topOutDelay
                ? (topOutBP.process(n2) * 1.35 + sin(2.0 * .pi * 2850.0 * pitch * ut) * 0.14) * exp(-ut * 310.0) * 0.42
                : 0.0

            let s = snap + clack + body + topOut
            return (s, s * 0.97 + topOut * 0.08)
        }
    }

    private static func makeClackySpacebar(format: AVAudioFormat, pitch: Double, seed: UInt64) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: seed)
        var clackBP = BiquadFilter(.bandpass(freq: 1120 * pitch, q: 2.6), sampleRate: sr)
        var snapBP = BiquadFilter(.bandpass(freq: 3150 * pitch, q: 1.9), sampleRate: sr)
        var bodyLP = BiquadFilter(.lowpass(freq: 420 * pitch, q: 1.3), sampleRate: sr)
        var phase = 0.0

        return makeStereoBuffer(format: format, duration: 0.074) { _, t, rate in
            let n = rng.nextSigned()
            let freq = (148.0 - 48.0 * min(1.0, t / 0.018)) * pitch
            phase += 2.0 * .pi * freq / rate

            let snap = snapBP.process(n) * exp(-t * 290.0) * 0.85
            let clack = (clackBP.process(n) * 1.85 + sin(2.0 * .pi * 920.0 * pitch * t) * 0.30) * exp(-t * 135.0) * 0.92
            let body = (sin(phase) * 0.84 + sin(phase * 2.0) * 0.28 + bodyLP.process(n) * 0.78) * exp(-t * 78.0) * 1.05
            let ut = max(0.0, t - 0.030)
            let topOut = t > 0.030 ? snapBP.process(n) * exp(-ut * 280.0) * 0.36 : 0.0

            let s = snap + clack + body + topOut
            return (s, s)
        }
    }

    private static func makeClackyBackspace(format: AVAudioFormat, pitch: Double, seed: UInt64) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: seed)
        var clackBP = BiquadFilter(.bandpass(freq: 1920 * pitch, q: 2.8), sampleRate: sr)
        var snapBP = BiquadFilter(.bandpass(freq: 3600 * pitch, q: 2.0), sampleRate: sr)

        return makeStereoBuffer(format: format, duration: 0.044) { _, t, _ in
            let n = rng.nextSigned()
            let snap = snapBP.process(n) * exp(-t * 420.0) * 0.72
            let clack = (clackBP.process(n) * 1.5 + sin(2.0 * .pi * 1580.0 * pitch * t) * 0.22) * exp(-t * 210.0) * 0.70
            let body = sin(2.0 * .pi * 380.0 * pitch * t) * exp(-t * 160.0) * 0.28
            let s = snap + clack + body
            return (s, s)
        }
    }

    private static func makeClackyEnter(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: 771337)
        var clackBP = BiquadFilter(.bandpass(freq: 1480, q: 2.7), sampleRate: sr)
        var snapBP = BiquadFilter(.bandpass(freq: 3100, q: 2.0), sampleRate: sr)
        var bodyLP = BiquadFilter(.lowpass(freq: 560, q: 1.2), sampleRate: sr)
        var phase = 0.0

        return makeStereoBuffer(format: format, duration: 0.072) { _, t, rate in
            let n = rng.nextSigned()
            let freq = 295.0 - 55.0 * min(1.0, t / 0.016)
            phase += 2.0 * .pi * freq / rate

            // Authoritative dual-stage stabilized Enter clack
            let snap = snapBP.process(n) * exp(-t * 340.0) * 0.74
            let clack = (clackBP.process(n) * 1.65 + sin(2.0 * .pi * 1140.0 * t) * 0.28) * exp(-t * 150.0) * 0.80
            let body = (sin(phase) * 0.56 + bodyLP.process(n) * 0.55) * exp(-t * 110.0) * 0.68
            let ut = max(0.0, t - 0.030)
            let returnSnap = t > 0.030 ? snapBP.process(n) * exp(-ut * 330.0) * 0.28 : 0.0

            let s = snap + clack + body + returnSnap
            return (s, s)
        }
    }

    private static func makeTerminalAmberPip(format: AVAudioFormat) -> AVAudioPCMBuffer {
        // Subtle, tasteful vintage CRT phosphor terminal confirmation blip (warm 880 Hz)
        return makeStereoBuffer(format: format, duration: 0.095) { _, t, _ in
            let attack = min(1.0, t / 0.004)
            let env = exp(-t * 42.0) * attack
            let fundamental = sin(2.0 * .pi * 880.0 * t) * 0.52
            let warmHarm = sin(2.0 * .pi * 1760.0 * t) * 0.08 * exp(-t * 65.0)
            let s = (fundamental + warmHarm) * env * 0.65
            return (s, s)
        }
    }

    private static func makeRibbonSwitchSound(format: AVAudioFormat) -> AVAudioPCMBuffer {
        // Crisp 1910s brass/steel ribbon selector lever snapping into its notched detent
        let sr = format.sampleRate
        var rng = FastRNG(seed: 0x511C_1914)
        var latchBP = BiquadFilter(.bandpass(freq: 2850, q: 2.8), sampleRate: sr)
        var detentBP = BiquadFilter(.bandpass(freq: 1420, q: 3.2), sampleRate: sr)
        var bodyLP = BiquadFilter(.lowpass(freq: 520, q: 1.2), sampleRate: sr)

        return makeStereoBuffer(format: format, duration: 0.058) { _, t, _ in
            let n1 = rng.nextSigned()
            let n2 = rng.nextSigned()

            // Stage 1: Lever lift click (0ms)
            let click1 = (latchBP.process(n1) * 1.45 + sin(2.0 * .pi * 2460.0 * t) * 0.24) * exp(-t * 360.0) * 0.68

            // Stage 2: Spring-loaded brass detent snap (~15ms)
            let dt = max(0.0, t - 0.015)
            let click2 = t >= 0.015
                ? (detentBP.process(n2) * 1.6 + sin(2.0 * .pi * 1680.0 * dt) * 0.30 + bodyLP.process(n1) * 0.55) * exp(-dt * 240.0) * 0.85
                : 0.0

            let s = click1 + click2
            return (s, s * 0.94)
        }
    }

    /// Synthesizes a tactile, organic paper page-turn sound (zero harsh static):
    /// - `.book`: light, crisp trade-paper lift + airy rustle + soft settle
    /// - `.heirloomBible`: deeper, warmer, more substantial heirloom-page sweep + fuller settle
    private static func makePaperPageTurnSound(
        format: AVAudioFormat,
        profile: PageTurnSoundProfile,
        pitch: Double,
        seed: UInt64
    ) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        var rng = FastRNG(seed: seed)
        let isBible = (profile == .heirloomBible)
        let duration = isBible ? 0.31 : 0.24

        // Smooth dual-band paper friction + warm page-body resonance + gentle settle
        var liftBP = BiquadFilter(.bandpass(freq: (isBible ? 1150 : 1850) * pitch, q: 1.6), sampleRate: sr)
        var sweepBP = BiquadFilter(.bandpass(freq: (isBible ? 760 : 1320) * pitch, q: 1.35), sampleRate: sr)
        var airBP = BiquadFilter(.bandpass(freq: (isBible ? 2150 : 2950) * pitch, q: 2.1), sampleRate: sr)
        var bodyLP = BiquadFilter(.lowpass(freq: (isBible ? 380 : 520) * pitch, q: 0.95), sampleRate: sr)
        var settleLP = BiquadFilter(.lowpass(freq: (isBible ? 310 : 440) * pitch, q: 1.1), sampleRate: sr)

        // Subtle low-frequency paper-flutter amplitude modulation
        let flutterHz = isBible ? 19.0 * pitch : 26.0 * pitch

        return makeStereoBuffer(format: format, duration: duration, stereoSpread: 0.12) { _, t, _ in
            let n1 = rng.nextSigned()
            let n2 = rng.nextSigned()
            let norm = t / duration

            // 1. Initial finger-lift paper edge whisper (0–32% of turn)
            let liftEnv = norm < 0.34 ? sin(.pi * (norm / 0.34)) : 0.0
            let lift = liftBP.process(n1) * liftEnv * (isBible ? 0.42 : 0.48)

            // 2. Main arched paper swoosh with organic flutter (12%–82% of turn)
            let sweepNorm = max(0.0, min(1.0, (norm - 0.10) / 0.72))
            let sweepWindow = (norm >= 0.10 && norm <= 0.82) ? pow(sin(.pi * sweepNorm), 1.35) : 0.0
            let flutter = 0.82 + 0.18 * sin(2.0 * .pi * flutterHz * t)
            let sweepMid = sweepBP.process(n1) * (isBible ? 0.88 : 0.68)
            let sweepAir = airBP.process(n2) * (isBible ? 0.30 : 0.42)
            let sweepBody = bodyLP.process(n2) * (isBible ? 0.72 : 0.36)
            let sweep = (sweepMid + sweepAir + sweepBody) * sweepWindow * flutter

            // 3. Soft paper settle onto the opposite page (68%–98% of turn)
            let settleNorm = max(0.0, min(1.0, (norm - 0.66) / 0.32))
            let settleWindow = (norm >= 0.66 && norm <= 0.98) ? sin(.pi * settleNorm) : 0.0
            let settle = settleLP.process(n1) * settleWindow * (isBible ? 0.68 : 0.44)

            // Gentle left-to-right stereo motion as the page crosses the gutter
            let panL = 1.08 - norm * 0.24
            let panR = 0.84 + norm * 0.24
            let total = lift + sweep + settle
            return (total * panL, total * panR)
        }
    }
}

// MARK: - Mechanical Typewriter & Amber CRT Terminal View

struct TypewriterView: View {
    @Bindable var store: SeekerStore

    @AppStorage("seeker.typewriter.machineMode") private var storedMachineMode: String = ""
    @AppStorage("seeker.typewriter.crtScanlines") private var crtScanlinesEnabled: Bool = true
    @AppStorage("seeker.typewriter.platenLock") private var platenLockEnabled: Bool = false
    @AppStorage("seeker.typewriter.ribbonColor") private var storedRibbonColor: String = TypewriterRibbonColor.black.rawValue
    @AppStorage("seeker.typewriter.crtPhosphor") private var storedCRTPhosphor: String = TerminalPhosphorPreset.falloutAmber.rawValue

    @State private var paperBounceOffset: CGFloat = 0
    @State private var activeKeyFlash: String = ""
    @State private var typebarStrikeActive: Bool = false
    @State private var typebarStrikeAngle: Double = 0
    @State private var carriageLeverKick: Double = 0
    @State private var cursorLine: Int = 1
    @State private var cursorColumn: Int = 0

    // Terminal live WPM & Sprint Timer state
    @State private var keystrokeTimestamps: [Date] = []
    @State private var liveWPM: Int = 0
    @State private var sprintMode: TerminalSprintMode = .min15
    @State private var sprintRunning: Bool = false
    @State private var sprintSecondsElapsed: Int = 0
    @State private var sprintCompleted: Bool = false

    private let terminalTickTimer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()
    private let maxMarginColumn: Int = 72

    private var activeMode: TypewriterMachineMode {
        if let parsed = TypewriterMachineMode(rawValue: storedMachineMode) {
            return parsed
        }
        return store.typewriterModel == .retro1980s ? .retro1980s : .classic1910s
    }

    private var activeRibbonColor: TypewriterRibbonColor {
        TypewriterRibbonColor(rawValue: storedRibbonColor) ?? .black
    }

    private var activePhosphor: TerminalPhosphorPreset {
        TerminalPhosphorPreset(rawValue: storedCRTPhosphor) ?? .falloutAmber
    }

    private var activeTheme: SeekerTheme {
        activeMode.seekerTheme(ribbon: activeRibbonColor, phosphor: activePhosphor)
    }

    private func selectRibbonColor(_ color: TypewriterRibbonColor) {
        guard activeRibbonColor != color else { return }
        withAnimation(.spring(response: 0.22, dampingFraction: 0.72)) {
            storedRibbonColor = color.rawValue
        }
        if store.typewriterSoundEnabled {
            TypewriterSoundEngine.shared.playRibbonSwitch(volume: store.typewriterVolume)
        }
    }

    private func toggleRibbonColor() {
        selectRibbonColor(activeRibbonColor == .black ? .red : .black)
    }

    private func selectPhosphor(_ preset: TerminalPhosphorPreset) {
        withAnimation(.easeInOut(duration: 0.18)) {
            storedCRTPhosphor = preset.rawValue
        }
    }

    private var formattedSprintTime: String {
        let displaySeconds: Int
        if let target = sprintMode.targetSeconds {
            displaySeconds = max(0, target - sprintSecondsElapsed)
        } else {
            displaySeconds = sprintSecondsElapsed
        }
        let mins = displaySeconds / 60
        let secs = displaySeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private func toggleSprintTimer() {
        if sprintCompleted {
            sprintSecondsElapsed = 0
            sprintCompleted = false
            sprintRunning = true
        } else {
            sprintRunning.toggle()
        }
    }

    private func resetSprintTimer(mode: TerminalSprintMode? = nil) {
        if let mode { sprintMode = mode }
        sprintRunning = false
        sprintSecondsElapsed = 0
        sprintCompleted = false
    }

    private func recomputeLiveWPM(now: Date = Date()) {
        let cutoff = now.addingTimeInterval(-30.0)
        keystrokeTimestamps.removeAll { $0 < cutoff }
        guard let last = keystrokeTimestamps.last, now.timeIntervalSince(last) <= 8.0 else {
            liveWPM = 0
            return
        }
        guard keystrokeTimestamps.count >= 4, let first = keystrokeTimestamps.first else {
            return
        }
        let spanSeconds = max(now.timeIntervalSince(first), 4.0)
        let wpm = Int(round((Double(keystrokeTimestamps.count) / 5.0) / (spanSeconds / 60.0)))
        liveWPM = min(max(wpm, 0), 260)
    }

    private func handleTerminalTick(_ now: Date) {
        recomputeLiveWPM(now: now)

        guard sprintRunning else { return }
        sprintSecondsElapsed += 1
        if let target = sprintMode.targetSeconds, sprintSecondsElapsed >= target {
            sprintSecondsElapsed = target
            sprintRunning = false
            sprintCompleted = true
            if store.typewriterSoundEnabled {
                TypewriterSoundEngine.shared.playBell(mode: .amberTerminal, volume: store.typewriterVolume)
            }
        }
    }

    private func selectMode(_ newMode: TypewriterMachineMode) {
        withAnimation(.easeInOut(duration: 0.20)) {
            storedMachineMode = newMode.rawValue
            switch newMode {
            case .classic1910s:
                store.typewriterModel = .classic1910s
                store.saveConfig()
            case .retro1980s:
                store.typewriterModel = .retro1980s
                store.saveConfig()
            case .amberTerminal:
                break
            }
        }
    }

    private var wordCount: Int {
        store.editorText.split { $0.isWhitespace || $0.isNewline }.count
    }

    private var charCount: Int {
        store.editorText.count
    }

    private var activeNoteTitle: String {
        if let url = store.activeNoteURL {
            return url.deletingPathExtension().lastPathComponent
        }
        return "UNTITLED.MD"
    }

    /// Subtle horizontal carriage shift for 1910s mechanical typewriter (-38pt ... +38pt)
    private var classicCarriageShift: CGFloat {
        let clamped = min(max(cursorColumn, 0), maxMarginColumn)
        let ratio = CGFloat(clamped) / CGFloat(maxMarginColumn)
        return (0.5 - ratio) * 76.0
    }

    var body: some View {
        ZStack {
            if activeMode == .amberTerminal {
                amberTerminalStage
            } else {
                physicalTypewriterStage
            }

            // Top-center Mode Switcher + Quick Audio Toggle (sits cleanly between app corner HUD buttons)
            VStack {
                topModeSwitcherBar
                    .padding(.top, 9)
                Spacer()
            }
            .zIndex(15)

            // Floating Typewriter Controls Popover (toggled via bottom-right slider button)
            if store.showWhimsicalControls {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        typewriterControlsPopover
                            .padding(.trailing, 16)
                            .padding(.bottom, 54)
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .bottomTrailing)))
                .zIndex(25)
            }
        }
        .onAppear {
            if storedMachineMode.isEmpty {
                storedMachineMode = store.typewriterModel == .retro1980s
                    ? TypewriterMachineMode.retro1980s.rawValue
                    : TypewriterMachineMode.classic1910s.rawValue
            }
        }
        .onReceive(terminalTickTimer) { now in
            handleTerminalTick(now)
        }
    }

    // MARK: - Top-Center Mode Switcher Bar

    private var topModeSwitcherBar: some View {
        let isTerminal = activeMode == .amberTerminal
        let isRetro = activeMode == .retro1980s
        let phosphorInk = activePhosphor.inkColor
        let phosphorBg = activePhosphor.bgColor
        let phosphorPillBg = activePhosphor.pillBgColor

        return HStack(spacing: 4) {
            HStack(spacing: 2) {
                ForEach(TypewriterMachineMode.allCases) { mode in
                    let isSelected = activeMode == mode
                    let swatch = mode == .amberTerminal ? phosphorInk : mode.swatchColor
                    Button {
                        selectMode(mode)
                    } label: {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(swatch)
                                .frame(width: 7, height: 7)
                                .overlay(
                                    Circle()
                                        .stroke(
                                            isTerminal ? phosphorInk.opacity(0.6) : Color.white.opacity(0.3),
                                            lineWidth: 0.6
                                        )
                                )
                            Text(mode.shortTitle)
                                .font(.system(size: 11, weight: isSelected ? .semibold : .medium, design: isTerminal ? .monospaced : .default))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .foregroundStyle(
                            isSelected
                                ? (isTerminal ? phosphorBg : (isRetro ? Color(hex: "#1E1D19") : Color(hex: "#F5EAD4")))
                                : (isTerminal ? phosphorInk.opacity(0.75) : Color.white.opacity(0.68))
                        )
                        .background(
                            Capsule()
                                .fill(
                                    isSelected
                                        ? (isTerminal ? phosphorInk : (isRetro ? Color(hex: "#E8E3D4") : Color(hex: "#9B7438").opacity(0.85)))
                                        : Color.clear
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(
                Capsule()
                    .fill(isTerminal ? phosphorPillBg.opacity(0.92) : Color.black.opacity(0.42))
            )
            .overlay(
                Capsule()
                    .stroke(
                        isTerminal ? phosphorInk.opacity(0.35) : Color.white.opacity(0.14),
                        lineWidth: 1
                    )
            )

            // Quick 1-click Platen-Lock Toggle (1910s & 1980s physical typewriter modes)
            if !isTerminal {
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        platenLockEnabled.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: platenLockEnabled ? "lock.fill" : "arrow.up.to.line")
                            .font(.system(size: 10, weight: .semibold))
                        Text("Platen")
                            .font(.system(size: 10.5, weight: platenLockEnabled ? .semibold : .medium))
                    }
                    .padding(.horizontal, 9)
                    .frame(height: 28)
                    .foregroundStyle(
                        platenLockEnabled
                            ? (isRetro ? Color(hex: "#1E1D19") : Color(hex: "#F5EAD4"))
                            : Color.white.opacity(0.72)
                    )
                    .background(
                        Capsule()
                            .fill(
                                platenLockEnabled
                                    ? (isRetro ? Color(hex: "#E8E3D4") : Color(hex: "#9B7438").opacity(0.88))
                                    : Color.black.opacity(0.42)
                            )
                    )
                    .overlay(
                        Capsule()
                            .stroke(
                                platenLockEnabled ? Color.white.opacity(0.28) : Color.white.opacity(0.14),
                                lineWidth: 1
                            )
                    )
                }
                .buttonStyle(.plain)
                .help(platenLockEnabled ? "Platen-Lock On: active line stays anchored near the roller" : "Enable Platen-Lock Typing Mode")
            }

            // Quick 1-click Sound Toggle
            Button {
                store.typewriterSoundEnabled.toggle()
                store.saveConfig()
            } label: {
                Image(systemName: store.typewriterSoundEnabled ? "speaker.wave.2.fill" : "speaker.slash")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(
                        isTerminal
                            ? phosphorInk.opacity(store.typewriterSoundEnabled ? 0.95 : 0.45)
                            : Color.white.opacity(store.typewriterSoundEnabled ? 0.85 : 0.42)
                    )
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(isTerminal ? phosphorPillBg.opacity(0.92) : Color.black.opacity(0.42))
                    )
                    .overlay(
                        Circle()
                            .stroke(
                                isTerminal ? phosphorInk.opacity(0.35) : Color.white.opacity(0.14),
                                lineWidth: 1
                            )
                    )
            }
            .buttonStyle(.plain)
            .help(store.typewriterSoundEnabled ? "Mute Typewriter Sounds" : "Enable Typewriter Sounds")
        }
    }

    // MARK: - Physical Typewriter Stage (1910s Classic Black & 1980s Retro Cream)

    private var physicalTypewriterStage: some View {
        GeometryReader { geo in
            // Responsive wide sizing so the machine & paper fill the window generously
            let availableWidth = max(620, geo.size.width - 36)
            let chassisWidth = min(max(geo.size.width * 0.84, 680), min(1160, availableWidth))
            let sheetWidth = min(max(chassisWidth * 0.80, 560), geo.size.width - 84)
            let carriageShift = activeMode == .classic1910s
                ? max(-min(38, (geo.size.width - sheetWidth) * 0.35), min(min(38, (geo.size.width - sheetWidth) * 0.35), classicCarriageShift))
                : 0

            ZStack {
                // Warm studio / desk backdrop
                activeMode.deskColor.ignoresSafeArea()

                // Soft overhead desk lamp radial vignette
                RadialGradient(
                    colors: [
                        (activeMode == .classic1910s ? Color(hex: "#C99A5A") : Color.white).opacity(0.08),
                        Color.clear,
                        Color.black.opacity(0.52)
                    ],
                    center: UnitPoint(x: 0.5, y: 0.32),
                    startRadius: 90,
                    endRadius: max(geo.size.width * 0.72, 620)
                )
                .ignoresSafeArea()

                // Subtle wood-desk grain sheen for 1910s Classic
                if activeMode == .classic1910s {
                    LinearGradient(
                        colors: [
                            Color(hex: "#2D2118").opacity(0.35),
                            Color.clear,
                            Color(hex: "#130D09").opacity(0.45)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                }

                VStack(spacing: 0) {
                    // Paper Sheet feeding upward out of the platen
                    paperSheet(width: sheetWidth)
                        .offset(x: carriageShift, y: paperBounceOffset)
                        .padding(.top, 46)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)

                    // Mechanical Typewriter Machine Body
                    if activeMode == .classic1910s {
                        classic1910sChassis(chassisWidth: chassisWidth, carriageShift: carriageShift)
                    } else {
                        retro1980sChassis(chassisWidth: chassisWidth)
                    }
                }
            }
        }
    }

    // MARK: - Paper Sheet Feeding Through Platen

    private func paperSheet(width: CGFloat) -> some View {
        ZStack {
            // Archival Cotton Bond Paper
            UnevenRoundedRectangle(
                topLeadingRadius: 3,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 3
            )
            .fill(activeMode.paperColor)
            .overlay(
                // Subtle tactile cotton-bond paper grain
                Image(nsImage: PaperGrainTexture.tile)
                    .resizable(resizingMode: .tile)
                    .opacity(activeMode == .classic1910s ? 0.065 : 0.035)
                    .blendMode(.multiply)
                    .allowsHitTesting(false)
            )
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: 3,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 3
                )
                .stroke(Color.black.opacity(0.10), lineWidth: 0.8)
            )
            .shadow(color: Color.black.opacity(0.45), radius: 22, x: 0, y: 8)

            // Faint red left margin guideline on 1910s cotton bond paper
            if activeMode == .classic1910s {
                HStack {
                    Rectangle()
                        .fill(Color(hex: "#B54A42").opacity(0.18))
                        .frame(width: 1)
                        .padding(.leading, 56)
                    Spacer()
                }
                .allowsHitTesting(false)
            }

            // Paper top edge highlight & deep platen nip shadow at bottom
            VStack {
                LinearGradient(
                    colors: [Color.white.opacity(0.35), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 8)
                Spacer()
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.20)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 22)
            }
            .allowsHitTesting(false)

            // Typewriter Editor Canvas
            TypewriterTextView(
                text: Binding(
                    get: { store.editorText },
                    set: { store.editorDidChange($0) }
                ),
                theme: activeTheme,
                mode: activeMode,
                fontSize: store.fontSize,
                lineSpacing: store.lineSpacing,
                platenLock: platenLockEnabled && activeMode != .amberTerminal,
                phosphorColor: activePhosphor.nsInkColor,
                focusTrigger: store.editorFocusTrigger,
                scrollToLine: $store.scrollToLineTrigger,
                onKeystroke: handleKeystroke,
                onCursorChange: { line, col in
                    cursorLine = line
                    cursorColumn = col
                    store.typewriterColumnCount = col
                }
            )
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .padding(.bottom, 8)
        }
        .frame(width: width)
    }

    // MARK: - Mode 1: 1910s Classic Black Cast-Iron Typewriter

    private func classic1910sChassis(chassisWidth: CGFloat, carriageShift: CGFloat) -> some View {
        let platenWidth = min(chassisWidth * 0.90, chassisWidth - 68)
        let keySize = min(max((chassisWidth - 96) / 13.0, 32), 46)
        let keySpacing = max(6, keySize * 0.22)

        return VStack(spacing: 0) {
            // Shifting Carriage Assembly: Return Lever + Knurled Knobs + Platen + Bail + Ruler
            ZStack(alignment: .bottom) {
                HStack(spacing: 0) {
                    // Curved Chrome Carriage Return Lever (kicks on Return!)
                    ZStack(alignment: .trailing) {
                        Capsule()
                            .fill(LinearGradient(
                                colors: [Color(hex: "#F2F4F7"), Color(hex: "#9BA1AB"), Color(hex: "#585C64")],
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                            .frame(width: 44, height: 6)
                            .rotationEffect(.degrees(-14 + carriageLeverKick), anchor: .trailing)
                            .offset(x: 6, y: -12)
                            .shadow(color: Color.black.opacity(0.45), radius: 3, y: 2)

                        // Knurled left platen knob
                        knurledPlatenKnob
                    }

                    // Chrome shaft
                    Rectangle()
                        .fill(LinearGradient(colors: [Color(hex: "#E5E8EE"), Color(hex: "#7F858F")], startPoint: .top, endPoint: .bottom))
                        .frame(width: 14, height: 7)

                    // Vulcanized Rubber Platen Roller + Chrome Paper Bail + Graduated Ruler
                    ZStack {
                        // Platen cylinder
                        RoundedRectangle(cornerRadius: 7)
                            .fill(LinearGradient(
                                colors: [
                                    Color(hex: "#3A3B3F"),
                                    Color(hex: "#1E1F22"),
                                    Color(hex: "#0F1012"),
                                    Color(hex: "#1E1F22")
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                            .frame(height: 28)
                            .overlay(
                                RoundedRectangle(cornerRadius: 7)
                                    .stroke(Color.white.opacity(0.10), lineWidth: 0.6)
                            )
                            .shadow(color: Color.black.opacity(0.62), radius: 7, y: 4)

                        // Chrome paper bail bar & dual rubber pinch rollers
                        HStack {
                            Spacer()
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(Color(hex: "#1C1D20"))
                                .frame(width: 22, height: 11)
                                .overlay(RoundedRectangle(cornerRadius: 2.5).stroke(Color.white.opacity(0.15), lineWidth: 0.6))
                            Spacer()
                            Spacer()
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(Color(hex: "#1C1D20"))
                                .frame(width: 22, height: 11)
                                .overlay(RoundedRectangle(cornerRadius: 2.5).stroke(Color.white.opacity(0.15), lineWidth: 0.6))
                            Spacer()
                        }
                        .overlay(
                            Rectangle()
                                .fill(LinearGradient(colors: [Color(hex: "#F2F4F8"), Color(hex: "#8E949E")], startPoint: .top, endPoint: .bottom))
                                .frame(height: 2.8)
                        )
                        .padding(.horizontal, 24)
                        .offset(y: -4)

                        // Graduated brass/ivory margin scale along lower platen lip
                        classicMarginRuler(width: platenWidth - 44)
                            .offset(y: 9)
                    }
                    .frame(width: platenWidth)

                    // Chrome shaft
                    Rectangle()
                        .fill(LinearGradient(colors: [Color(hex: "#E5E8EE"), Color(hex: "#7F858F")], startPoint: .top, endPoint: .bottom))
                        .frame(width: 14, height: 7)

                    // Knurled right platen knob
                    knurledPlatenKnob
                }
                .offset(x: carriageShift)

                // Stationary Center Printing Point: Ribbon Vibrator & Striking Steel Typebar
                ZStack {
                    let isRedRibbon = activeRibbonColor == .red
                    let ribbonRestY: CGFloat = isRedRibbon ? -0.5 : 2.5
                    let ribbonStrikeY: CGFloat = isRedRibbon ? -6.2 : -2.2

                    // Black/Red Silk Ribbon Vibrator Fork
                    HStack(spacing: 14) {
                        Rectangle()
                            .fill(LinearGradient(colors: [Color(hex: "#C5CBD4"), Color(hex: "#6B7078")], startPoint: .top, endPoint: .bottom))
                            .frame(width: 2.5, height: 17)
                        Rectangle()
                            .fill(LinearGradient(colors: [Color(hex: "#C5CBD4"), Color(hex: "#6B7078")], startPoint: .top, endPoint: .bottom))
                            .frame(width: 2.5, height: 17)
                    }
                    .overlay(
                        VStack(spacing: 0) {
                            Color(hex: "#19191B").frame(width: 28, height: 3.5)
                            Color(hex: "#A62620").frame(width: 28, height: 3.0)
                        }
                        .offset(y: typebarStrikeActive ? ribbonStrikeY : ribbonRestY)
                    )
                    .animation(.easeOut(duration: 0.045), value: typebarStrikeActive)
                    .animation(.spring(response: 0.22, dampingFraction: 0.72), value: activeRibbonColor)

                    // Snapping steel typebar hammer
                    if typebarStrikeActive {
                        Capsule()
                            .fill(LinearGradient(colors: [Color(hex: "#F2F5F9"), Color(hex: "#8B919A")], startPoint: .top, endPoint: .bottom))
                            .frame(width: 4.5, height: 28)
                            .rotationEffect(.degrees(typebarStrikeAngle), anchor: .bottom)
                            .offset(y: -6)
                            .transition(.opacity)
                    }
                }
                .offset(y: 2)
            }
            .zIndex(3)

            // Cast-Iron Gloss/Matte Enamel Chassis + Typebar Basket + Ribbon Spools + Round Glass Keys
            VStack(spacing: 0) {
                // Upper Deck: Dual Ribbon Spool Domes + Slotted Typebar Basket + Gold Nameplate + Ribbon Lever
                ZStack {
                    HStack(alignment: .center, spacing: 16) {
                        // Left brass-rimmed ribbon spool cover
                        ribbonSpoolDome

                        Spacer(minLength: 8)

                        VStack(spacing: 5) {
                            // Recessed slotted semi-circular typebar basket
                            typebarBasketView(width: min(260, chassisWidth * 0.30))

                            // Embossed gold-leaf nameplate
                            Text(activeMode.badgeText)
                                .font(.system(size: 10, weight: .semibold, design: .serif))
                                .tracking(3.2)
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [Color(hex: "#F0CF7F"), Color(hex: "#C6983F"), Color(hex: "#E8C36B")],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                        }

                        Spacer(minLength: 8)

                        // Right brass-rimmed ribbon spool cover
                        ribbonSpoolDome
                    }

                    // Tactile Clickable Black/Red Silk Ribbon Selector Lever (right deck, inboard of spool)
                    HStack {
                        Spacer()
                        classicRibbonSelectorLever
                            .padding(.trailing, 48)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 8)
                .padding(.bottom, 6)

                // Double Gold-Leaf Pinstripe Divider
                VStack(spacing: 2) {
                    Rectangle()
                        .fill(LinearGradient(
                            colors: [Color.clear, Color(hex: "#D5AE56").opacity(0.75), Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(height: 1)
                    Rectangle()
                        .fill(LinearGradient(
                            colors: [Color.clear, Color(hex: "#D5AE56").opacity(0.32), Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(height: 0.6)
                }
                .padding(.horizontal, 48)
                .padding(.bottom, 8)

                // 4-Row Round Glass-Topped Nickel-Rimmed Keyboard + Mechanical Spacebar
                VStack(spacing: 5.5) {
                    classicKeyRow(["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "⌫"], keySize: keySize, spacing: keySpacing)
                    classicKeyRow(["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "[", "]"], keySize: keySize, spacing: keySpacing)
                        .padding(.leading, 10)
                    classicKeyRow(["A", "S", "D", "F", "G", "H", "J", "K", "L", ";", "'", "↩"], keySize: keySize, spacing: keySpacing)
                        .padding(.leading, 20)
                    classicKeyRow(["Z", "X", "C", "V", "B", "N", "M", ",", ".", "/"], keySize: keySize, spacing: keySpacing)
                        .padding(.leading, 12)

                    // Heavy Bakelite / Cast-Enamel Spacebar
                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(LinearGradient(
                                colors: activeKeyFlash == " "
                                    ? [Color(hex: "#151517"), Color(hex: "#0A0A0C")]
                                    : [Color(hex: "#323438"), Color(hex: "#17181B"), Color(hex: "#0D0E10")],
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                            .frame(width: min(320, chassisWidth * 0.36), height: 17)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(
                                        LinearGradient(colors: [Color(hex: "#B5BBC5").opacity(0.65), Color(hex: "#4C5058").opacity(0.4)], startPoint: .top, endPoint: .bottom),
                                        lineWidth: 1
                                    )
                            )
                            .offset(y: activeKeyFlash == " " ? 2.5 : 0)
                            .shadow(color: Color.black.opacity(activeKeyFlash == " " ? 0.15 : 0.6), radius: activeKeyFlash == " " ? 1 : 4, y: activeKeyFlash == " " ? 0 : 2.5)
                    }
                    .padding(.top, 2)
                }
                .padding(.bottom, 12)
            }
            .frame(width: chassisWidth)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: 20,
                    bottomLeadingRadius: 12,
                    bottomTrailingRadius: 12,
                    topTrailingRadius: 20
                )
                .fill(LinearGradient(
                    colors: [Color(hex: "#282A2E"), Color(hex: "#16171A"), Color(hex: "#0C0D0F")],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .overlay(
                    // Glossy cast-iron top specular edge + brass trim border
                    UnevenRoundedRectangle(
                        topLeadingRadius: 20,
                        bottomLeadingRadius: 12,
                        bottomTrailingRadius: 12,
                        topTrailingRadius: 20
                    )
                    .stroke(
                        LinearGradient(
                            colors: [Color(hex: "#D5AE56").opacity(0.45), Color(hex: "#8A6D30").opacity(0.22), Color.white.opacity(0.08)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1.2
                    )
                )
                .shadow(color: Color.black.opacity(0.72), radius: 22, y: -3)
            )
            .padding(.bottom, 48)
        }
    }

    private var knurledPlatenKnob: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4.5)
                .fill(LinearGradient(
                    colors: [Color(hex: "#585B61"), Color(hex: "#1F2023"), Color(hex: "#3D4045")],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .frame(width: 26, height: 24)
            HStack(spacing: 2.5) {
                ForEach(0..<5, id: \.self) { _ in
                    Rectangle()
                        .fill(Color.white.opacity(0.14))
                        .frame(width: 1, height: 18)
                }
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 4.5).stroke(Color.white.opacity(0.24), lineWidth: 0.8))
    }

    private var ribbonSpoolDome: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [Color(hex: "#2E3035"), Color(hex: "#111214")], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 34, height: 34)
                .overlay(Circle().stroke(Color(hex: "#C9A14A").opacity(0.45), lineWidth: 1))
            Circle()
                .fill(LinearGradient(colors: [Color(hex: "#DFB864"), Color(hex: "#8B6A28")], startPoint: .top, endPoint: .bottom))
                .frame(width: 9, height: 9)
        }
        .shadow(color: Color.black.opacity(0.45), radius: 4, y: 2)
    }

    private var classicRibbonSelectorLever: some View {
        let isRed = activeRibbonColor == .red

        return Button {
            toggleRibbonColor()
        } label: {
            HStack(spacing: 6) {
                // Dual enamel color-indicator studs (Black / Red)
                VStack(spacing: 4) {
                    Circle()
                        .fill(Color(hex: "#1A1A1D"))
                        .frame(width: 7, height: 7)
                        .overlay(
                            Circle()
                                .stroke(
                                    !isRed ? Color(hex: "#E8C36B") : Color.white.opacity(0.24),
                                    lineWidth: !isRed ? 1.3 : 0.7
                                )
                        )
                    Circle()
                        .fill(Color(hex: "#B82922"))
                        .frame(width: 7, height: 7)
                        .overlay(
                            Circle()
                                .stroke(
                                    isRed ? Color(hex: "#E8C36B") : Color.white.opacity(0.24),
                                    lineWidth: isRed ? 1.3 : 0.7
                                )
                        )
                }

                // Pivoting chrome/brass mechanical selector lever in recessed slot
                ZStack {
                    Capsule()
                        .fill(Color(hex: "#090A0C"))
                        .frame(width: 7, height: 22)
                        .overlay(
                            Capsule()
                                .stroke(Color(hex: "#C9A14A").opacity(0.42), lineWidth: 0.8)
                        )

                    // Lever arm & knurled brass tip
                    VStack(spacing: 0) {
                        Circle()
                            .fill(LinearGradient(
                                colors: isRed
                                    ? [Color(hex: "#D9463E"), Color(hex: "#8E221D")]
                                    : [Color(hex: "#F2E2B6"), Color(hex: "#B58A38")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                            .frame(width: 9, height: 9)
                            .overlay(Circle().stroke(Color.black.opacity(0.45), lineWidth: 0.7))
                            .shadow(color: Color.black.opacity(0.55), radius: 1.8, y: 1)
                    }
                    .offset(y: isRed ? 6 : -6)
                    .animation(.spring(response: 0.22, dampingFraction: 0.72), value: isRed)
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(LinearGradient(
                        colors: [Color(hex: "#222428"), Color(hex: "#121316")],
                        startPoint: .top,
                        endPoint: .bottom
                    ))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color(hex: "#C9A14A").opacity(0.42), lineWidth: 0.9)
            )
            .shadow(color: Color.black.opacity(0.45), radius: 3, y: 1.5)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering {
                NSCursor.pointingHand.push()
            } else {
                NSCursor.pop()
            }
        }
        .help("Silk Ribbon Ink: \(activeRibbonColor.displayName) — Click to switch between Black & Red")
    }

    private func typebarBasketView(width: CGFloat) -> some View {
        Canvas { context, size in
            let centerX = size.width / 2
            let centerY = size.height + 16
            let armCount = 19
            for i in 0..<armCount {
                let frac = Double(i) / Double(armCount - 1)
                let angle = -0.95 + frac * 1.90
                let startR = size.height * 0.45
                let endR = size.height + 10
                let p1 = CGPoint(x: centerX + CGFloat(sin(angle)) * startR, y: centerY - CGFloat(cos(angle)) * startR)
                let p2 = CGPoint(x: centerX + CGFloat(sin(angle)) * endR, y: centerY - CGFloat(cos(angle)) * endR)
                var path = Path()
                path.move(to: p1)
                path.addLine(to: p2)
                context.stroke(path, with: .color(Color(hex: "#8D939E").opacity(0.42)), lineWidth: 1.2)
            }
        }
        .frame(width: width, height: 18)
        .background(
            Capsule()
                .fill(Color(hex: "#08090B"))
                .overlay(Capsule().stroke(Color(hex: "#52565E").opacity(0.45), lineWidth: 0.8))
        )
        .clipShape(Capsule())
    }

    private func classicMarginRuler(width: CGFloat) -> some View {
        let clampedCol = min(max(cursorColumn, 0), maxMarginColumn)
        let pointerX = (CGFloat(clampedCol) / CGFloat(maxMarginColumn)) * width

        return ZStack(alignment: .leading) {
            Rectangle()
                .fill(Color(hex: "#141518").opacity(0.88))
                .frame(width: width, height: 9)
                .overlay(
                    HStack(spacing: 0) {
                        ForEach(0..<15, id: \.self) { idx in
                            Rectangle()
                                .fill(Color(hex: "#DFC07A").opacity(idx % 2 == 0 ? 0.65 : 0.30))
                                .frame(width: 0.8, height: idx % 2 == 0 ? 6 : 3.5)
                            if idx < 14 { Spacer(minLength: 0) }
                        }
                    }
                    .padding(.horizontal, 4)
                )

            // Red-tipped brass margin indicator needle
            TrianglePointer()
                .fill(Color(hex: "#D64933"))
                .frame(width: 7, height: 6)
                .offset(x: max(0, min(width - 7, pointerX - 3.5)), y: -1)
        }
        .frame(width: width, height: 9)
    }

    private func classicKeyRow(_ keys: [String], keySize: CGFloat, spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(keys, id: \.self) { label in
                let pressed = activeKeyFlash.uppercased() == label
                let isSpecial = label == "↩" || label == "⌫"
                ZStack {
                    // Outer bright nickel/chrome rim
                    Circle()
                        .fill(LinearGradient(
                            colors: [Color(hex: "#E6EAF0"), Color(hex: "#9DA3AD"), Color(hex: "#61666E")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                        .frame(width: keySize, height: keySize)

                    // Inner recessed glass key face
                    Circle()
                        .fill(
                            pressed
                                ? Color(hex: "#382D1E")
                                : (isSpecial ? Color(hex: "#25201A") : Color(hex: "#151618"))
                        )
                        .frame(width: keySize - 5, height: keySize - 5)

                    // Subtle curved glass reflection arc
                    Circle()
                        .trim(from: 0.58, to: 0.90)
                        .stroke(Color.white.opacity(pressed ? 0.06 : 0.22), lineWidth: 1.1)
                        .frame(width: keySize - 8, height: keySize - 8)

                    Text(label)
                        .font(.system(size: max(9, keySize * 0.35), weight: .bold, design: .serif))
                        .foregroundStyle(isSpecial ? Color(hex: "#E3BE6E") : Color(hex: "#F2E9D4"))
                }
                .offset(y: pressed ? 2.5 : 0)
                .shadow(color: Color.black.opacity(pressed ? 0.15 : 0.55), radius: pressed ? 0.8 : 2.5, y: pressed ? 0 : 2.2)
            }
        }
    }

    // MARK: - Mode 2: 1980s Retro Cream (Sculpted Selectric / Brother Aesthetic)

    private func retro1980sChassis(chassisWidth: CGFloat) -> some View {
        let keyWidth = min(max((chassisWidth - 88) / 14.2, 34), 52)
        let keyHeight: CGFloat = 30
        let keySpacing: CGFloat = max(5.5, keyWidth * 0.16)
        let platenWidth = min(chassisWidth * 0.92, chassisWidth - 36)
        let clampedCol = min(max(cursorColumn, 0), maxMarginColumn)
        let headRatio = CGFloat(clampedCol) / CGFloat(maxMarginColumn)

        return VStack(spacing: 0) {
            // Wide Platen + Smoked Acrylic Paper Bail + Gliding Daisy-Wheel Printhead Indicator
            ZStack {
                RoundedRectangle(cornerRadius: 5)
                    .fill(LinearGradient(
                        colors: [Color(hex: "#D5D0BE"), Color(hex: "#B8B29F")],
                        startPoint: .top,
                        endPoint: .bottom
                    ))
                    .frame(height: 22)
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color(hex: "#9B9584"), lineWidth: 0.8))

                // Smoked translucent paper bail bar
                RoundedRectangle(cornerRadius: 2.5)
                    .fill(Color(hex: "#25272B").opacity(0.55))
                    .frame(height: 9)
                    .padding(.horizontal, 28)

                // Subtle gliding printhead indicator
                GeometryReader { bailGeo in
                    let trackW = max(1, bailGeo.size.width - 76)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(hex: "#E06127"))
                        .frame(width: 14, height: 4)
                        .offset(x: 38 + headRatio * (trackW - 14), y: 9)
                        .animation(.easeOut(duration: 0.08), value: headRatio)
                }
                .frame(height: 22)
            }
            .frame(width: platenWidth)
            .zIndex(2)

            // Sculpted Putty/Cream Wedge Shell
            VStack(spacing: 9) {
                // Top Control Deck: Rainbow Badge + Recessed Phosphor LCD + Status LEDs + Acoustic Vents
                HStack(spacing: 14) {
                    HStack(spacing: 7) {
                        VStack(spacing: 1.2) {
                            Color(hex: "#61BB46").frame(width: 12, height: 2.2)
                            Color(hex: "#FDB827").frame(width: 12, height: 2.2)
                            Color(hex: "#F5821F").frame(width: 12, height: 2.2)
                            Color(hex: "#E03A3E").frame(width: 12, height: 2.2)
                            Color(hex: "#009DDC").frame(width: 12, height: 2.2)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 1))

                        VStack(alignment: .leading, spacing: 1) {
                            Text(activeMode.badgeText)
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .tracking(1.4)
                                .foregroundStyle(Color(hex: "#3E3B33"))
                            Text("GASKET · THOCK EDITION")
                                .font(.system(size: 7.5, weight: .semibold, design: .monospaced))
                                .tracking(1.1)
                                .foregroundStyle(Color(hex: "#7A7466"))
                        }
                    }

                    Spacer()

                    // Recessed Retro Status LCD Strip
                    HStack(spacing: 12) {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(Color(hex: "#4AF626"))
                                .frame(width: 5.5, height: 5.5)
                                .shadow(color: Color(hex: "#4AF626").opacity(0.85), radius: 3)
                            Text("PWR")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color(hex: "#73F76A").opacity(0.75))
                        }

                        Text("LN:\(String(format: "%02d", cursorLine))  COL:\(String(format: "%02d", cursorColumn))  WDS:\(wordCount)")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(Color(hex: "#86FA7C"))

                        Circle()
                            .fill(store.hasUnsavedChanges ? Color(hex: "#FFB020") : Color(hex: "#3A4A3A"))
                            .frame(width: 5.5, height: 5.5)
                            .shadow(color: store.hasUnsavedChanges ? Color(hex: "#FFB020").opacity(0.75) : .clear, radius: 3)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Color(hex: "#151E16"))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(hex: "#8F8A7B"), lineWidth: 1))

                    Spacer()

                    // Molded vintage louver vents
                    HStack(spacing: 3.5) {
                        ForEach(0..<8, id: \.self) { _ in
                            Capsule()
                                .fill(Color(hex: "#9B9584"))
                                .frame(width: 3, height: 14)
                        }
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 10)

                // Recessed Dark Keywell + 4-Row Sculpted Cylindrical/Spherical Keycaps
                VStack(spacing: 5) {
                    retroKeyRow(["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=", "⌫"], keyWidth: keyWidth, keyHeight: keyHeight, spacing: keySpacing)
                    retroKeyRow(["⇥", "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "[", "]"], keyWidth: keyWidth, keyHeight: keyHeight, spacing: keySpacing)
                    retroKeyRow(["A", "S", "D", "F", "G", "H", "J", "K", "L", ";", "'", "↩"], keyWidth: keyWidth, keyHeight: keyHeight, spacing: keySpacing)
                    retroKeyRow(["⇧", "Z", "X", "C", "V", "B", "N", "M", ",", ".", "/", "⇧"], keyWidth: keyWidth, keyHeight: keyHeight, spacing: keySpacing)

                    // Sculpted Wide Stabilized Spacebar
                    RoundedRectangle(cornerRadius: 5)
                        .fill(LinearGradient(
                            colors: activeKeyFlash == " "
                                ? [Color(hex: "#CBC6B5"), Color(hex: "#B8B2A0")]
                                : [Color(hex: "#F4F1E6"), Color(hex: "#DCD7C6")],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                        .frame(width: min(440, chassisWidth * 0.48), height: 24)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(Color.white.opacity(0.55), lineWidth: 0.7)
                                .padding(1.5)
                        )
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color(hex: "#9E9886"), lineWidth: 1))
                        .offset(y: activeKeyFlash == " " ? 2.2 : 0)
                        .shadow(color: Color.black.opacity(activeKeyFlash == " " ? 0.1 : 0.28), radius: activeKeyFlash == " " ? 0.5 : 2, y: activeKeyFlash == " " ? 0 : 2)
                        .padding(.top, 1)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(Color(hex: "#BEB8A6").opacity(0.55))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: "#A29C8A"), lineWidth: 1))
                .padding(.horizontal, 18)
                .padding(.bottom, 12)
            }
            .frame(width: chassisWidth)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: 12,
                    bottomLeadingRadius: 14,
                    bottomTrailingRadius: 14,
                    topTrailingRadius: 12
                )
                .fill(LinearGradient(
                    colors: [Color(hex: "#EDE9DC"), Color(hex: "#DCD7C7"), Color(hex: "#C9C3B2")],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 12,
                        bottomLeadingRadius: 14,
                        bottomTrailingRadius: 14,
                        topTrailingRadius: 12
                    )
                    .stroke(Color(hex: "#9E9886"), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.50), radius: 18, y: -2)
            )
            .padding(.bottom, 48)
        }
    }

    private func retroKeyRow(_ keys: [String], keyWidth: CGFloat, keyHeight: CGFloat, spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, label in
                let pressed = activeKeyFlash.uppercased() == label
                let isReturn = label == "↩"
                let isAccentMod = label == "⌫" || label == "⇥" || label == "⇧"

                let fillTop: Color = isReturn
                    ? Color(hex: "#E86C2C")
                    : (isAccentMod ? Color(hex: "#9C978A") : Color(hex: "#F5F2E8"))
                let fillBottom: Color = isReturn
                    ? Color(hex: "#C54E17")
                    : (isAccentMod ? Color(hex: "#7F7B6F") : Color(hex: "#DDD8C7"))
                let textCol: Color = (isReturn || isAccentMod) ? .white : Color(hex: "#32302A")

                let w: CGFloat = isReturn
                    ? keyWidth * 1.75
                    : (label == "⌫" ? keyWidth * 1.45 : (label == "⇧" || label == "⇥" ? keyWidth * 1.32 : keyWidth))

                ZStack {
                    // Keycap sculpted base
                    RoundedRectangle(cornerRadius: 4.5)
                        .fill(LinearGradient(colors: [fillTop, fillBottom], startPoint: .top, endPoint: .bottom))
                        .overlay(
                            // Concave spherical top dish highlight
                            RoundedRectangle(cornerRadius: 3.5)
                                .fill(Color.white.opacity(isReturn ? 0.10 : (isAccentMod ? 0.08 : 0.35)))
                                .padding(.horizontal, 3)
                                .padding(.top, 2)
                                .padding(.bottom, 5)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4.5)
                                .stroke(Color.black.opacity(0.24), lineWidth: 0.8)
                        )

                    Text(label)
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(textCol)
                }
                .frame(width: w, height: keyHeight)
                .offset(y: pressed ? 2.2 : 0)
                .shadow(color: Color.black.opacity(pressed ? 0.08 : 0.28), radius: pressed ? 0.5 : 1.8, y: pressed ? 0 : 1.8)
            }
        }
    }

    // MARK: - Mode 3: CRT Terminal (Fallout Amber / P31 Green / P1 Paper-White, Ultra-Legible)

    private var amberTerminalStage: some View {
        let phosphor = activePhosphor
        let ink = phosphor.inkColor
        let inkMuted = phosphor.inkMutedColor
        let crtBg = phosphor.bgColor

        return GeometryReader { geo in
            let terminalContentWidth = min(max(geo.size.width - 88, 600), 1040)

            ZStack {
                // Deep phosphor screen base
                crtBg.ignoresSafeArea()

                // Soft central phosphor bloom (very restrained for clean legibility)
                RadialGradient(
                    colors: phosphor.bloomColors,
                    center: .center,
                    startRadius: 60,
                    endRadius: max(geo.size.width, geo.size.height) * 0.72
                )
                .ignoresSafeArea()

                // Main Terminal Layout
                VStack(spacing: 0) {
                    // Minimal Retro Terminal Header (sits cleanly below the top switcher bar)
                    VStack(spacing: 6) {
                        HStack(spacing: 12) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(ink)
                                    .frame(width: 6, height: 6)
                                    .shadow(color: ink.opacity(0.8), radius: 4)
                                Text("SEEKER-TERM v2.4 // \(phosphor.headerCode)")
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .tracking(1.1)
                                    .foregroundStyle(ink.opacity(0.88))
                            }

                            Spacer()

                            // Compact Phosphor Preset Switcher Dots
                            HStack(spacing: 5) {
                                ForEach(TerminalPhosphorPreset.allCases) { preset in
                                    let selected = preset == phosphor
                                    Button {
                                        selectPhosphor(preset)
                                    } label: {
                                        Circle()
                                            .fill(preset.inkColor.opacity(selected ? 0.95 : 0.42))
                                            .frame(width: selected ? 8 : 6.5, height: selected ? 8 : 6.5)
                                            .overlay(
                                                Circle()
                                                    .stroke(preset.inkColor, lineWidth: selected ? 1.2 : 0)
                                                    .padding(-2)
                                            )
                                            .shadow(color: selected ? preset.inkColor.opacity(0.65) : .clear, radius: 3)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Phosphor: \(preset.displayName)")
                                }
                            }
                            .padding(.horizontal, 4)

                            Button {
                                withAnimation(.easeInOut(duration: 0.15)) {
                                    store.showMarkdownPreview.toggle()
                                }
                            } label: {
                                Text(store.showMarkdownPreview ? "[EDIT]" : "[MD PREVIEW]")
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(store.showMarkdownPreview ? crtBg : ink.opacity(0.88))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 3)
                                            .fill(store.showMarkdownPreview ? ink : ink.opacity(0.08))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 3)
                                            .stroke(ink.opacity(0.38), lineWidth: 0.8)
                                    )
                            }
                            .buttonStyle(.plain)
                            .help("Toggle Rendered Markdown Preview (⌘⇧P)")

                            Text(activeNoteTitle.uppercased() + (store.hasUnsavedChanges ? " *" : ""))
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(ink.opacity(0.78))
                                .lineLimit(1)
                        }

                        Rectangle()
                            .fill(ink.opacity(0.28))
                            .frame(height: 1)
                    }
                    .frame(width: terminalContentWidth)
                    .padding(.top, 52)

                    // Full-Height Ultra-Legible Phosphor Editor or Rendered CRT Markdown Preview
                    if store.showMarkdownPreview {
                        crtMarkdownPreview(phosphor: phosphor)
                            .frame(width: terminalContentWidth)
                            .frame(maxHeight: .infinity)
                    } else {
                        TypewriterTextView(
                            text: Binding(
                                get: { store.editorText },
                                set: { store.editorDidChange($0) }
                            ),
                            theme: activeTheme,
                            mode: .amberTerminal,
                            fontSize: store.fontSize,
                            lineSpacing: store.lineSpacing,
                            platenLock: false,
                            phosphorColor: phosphor.nsInkColor,
                            focusTrigger: store.editorFocusTrigger,
                            scrollToLine: $store.scrollToLineTrigger,
                            onKeystroke: handleKeystroke,
                            onCursorChange: { line, col in
                                cursorLine = line
                                cursorColumn = col
                                store.typewriterColumnCount = col
                            }
                        )
                        .frame(width: terminalContentWidth)
                        .frame(maxHeight: .infinity)
                    }

                    // Minimal Retro Terminal Footer Status Bar (clears bottom HUD cleanly)
                    VStack(spacing: 6) {
                        Rectangle()
                            .fill(ink.opacity(0.24))
                            .frame(height: 1)

                        HStack(spacing: 10) {
                            Text("LN \(String(format: "%02d", cursorLine))  COL \(String(format: "%02d", cursorColumn))")
                            Text("·")
                                .foregroundStyle(inkMuted.opacity(0.55))
                            Text("WDS \(wordCount)")
                            Text("·")
                                .foregroundStyle(inkMuted.opacity(0.55))
                            Text("CHR \(charCount)")
                            Text("·")
                                .foregroundStyle(inkMuted.opacity(0.55))
                            Text(liveWPM > 0 ? "WPM \(liveWPM)" : "WPM --")
                                .foregroundStyle(liveWPM > 0 ? ink.opacity(0.92) : inkMuted)
                                .monospacedDigit()

                            Spacer(minLength: 8)

                            // Clickable Sprint Timer (click time to start/pause, menu to pick 5m / 15m / 25m / Stopwatch / Reset)
                            HStack(spacing: 4) {
                                Button {
                                    toggleSprintTimer()
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: sprintCompleted ? "checkmark.circle.fill" : (sprintRunning ? "pause.fill" : "play.fill"))
                                            .font(.system(size: 8.5, weight: .semibold))
                                        Text(sprintCompleted ? "DONE \(formattedSprintTime)" : formattedSprintTime)
                                            .monospacedDigit()
                                    }
                                    .foregroundStyle((sprintRunning || sprintCompleted) ? ink : inkMuted)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        RoundedRectangle(cornerRadius: 3)
                                            .fill(ink.opacity((sprintRunning || sprintCompleted) ? 0.14 : 0.06))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 3)
                                            .stroke(ink.opacity((sprintRunning || sprintCompleted) ? 0.42 : 0.18), lineWidth: 0.7)
                                    )
                                }
                                .buttonStyle(.plain)
                                .help(sprintRunning ? "Pause Writing Sprint" : (sprintCompleted ? "Restart Writing Sprint" : "Start Writing Sprint"))

                                Menu {
                                    ForEach(TerminalSprintMode.allCases) { m in
                                        Button {
                                            resetSprintTimer(mode: m)
                                        } label: {
                                            if m == sprintMode {
                                                Label(m.menuTitle, systemImage: "checkmark")
                                            } else {
                                                Text(m.menuTitle)
                                            }
                                        }
                                    }
                                    Divider()
                                    Button("Reset Timer") {
                                        resetSprintTimer()
                                    }
                                } label: {
                                    Text(sprintMode.shortLabel)
                                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(inkMuted)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(ink.opacity(0.05))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 3)
                                                .stroke(ink.opacity(0.18), lineWidth: 0.7)
                                        )
                                }
                                .menuStyle(.borderlessButton)
                                .fixedSize()
                                .help("Select Sprint Duration or Stopwatch")
                            }

                            Text("·")
                                .foregroundStyle(inkMuted.opacity(0.55))
                            Text(store.typewriterSoundEnabled ? "AUDIO: ON" : "AUDIO: MUTE")
                        }
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(inkMuted)
                    }
                    .frame(width: terminalContentWidth)
                    .padding(.bottom, 52)
                }

                // Restrained, optional CRT scanlines (very subtle opacity — zero eye strain)
                if crtScanlinesEnabled {
                    Canvas { context, size in
                        var y: CGFloat = 0
                        while y < size.height {
                            let rect = CGRect(x: 0, y: y, width: size.width, height: 1)
                            context.fill(Path(rect), with: .color(Color.black.opacity(0.11)))
                            y += 3
                        }
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                }

                // Gentle edge vignette + subtle bezel border
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(
                        LinearGradient(
                            colors: [ink.opacity(0.14), Color.black.opacity(0.55), ink.opacity(0.08)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
                    .padding(6)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
    }

    // MARK: - CRT Phosphor Markdown Preview

    private func crtMarkdownPreview(phosphor: TerminalPhosphorPreset) -> some View {
        let ink = phosphor.inkColor
        let muted = phosphor.inkMutedColor
        let lines = store.editorText.components(separatedBy: .newlines)

        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if store.editorText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("// NO DOCUMENT CONTENT — PRESS ⌘⇧P TO EDIT")
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(muted)
                        .padding(.top, 24)
                } else {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, rawLine in
                        crtPreviewLine(rawLine, ink: ink, muted: muted)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 22)
        }
    }

    @ViewBuilder
    private func crtPreviewLine(_ raw: String, ink: Color, muted: Color) -> some View {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        let baseSize = max(14.0, store.fontSize - 1.5)

        if trimmed.isEmpty {
            Color.clear.frame(height: 6)
        } else if trimmed == "---" || trimmed == "***" || trimmed == "___" {
            Rectangle()
                .fill(ink.opacity(0.35))
                .frame(height: 1)
                .padding(.vertical, 6)
        } else if trimmed.hasPrefix("### ") {
            crtInlineText(String(trimmed.dropFirst(4)), size: baseSize * 1.15, weight: .bold, ink: ink)
                .padding(.top, 6)
        } else if trimmed.hasPrefix("## ") {
            crtInlineText(String(trimmed.dropFirst(3)), size: baseSize * 1.32, weight: .bold, ink: ink)
                .padding(.top, 8)
                .overlay(alignment: .bottomLeading) {
                    Rectangle().fill(ink.opacity(0.25)).frame(height: 1).offset(y: 4)
                }
        } else if trimmed.hasPrefix("# ") {
            crtInlineText(String(trimmed.dropFirst(2)), size: baseSize * 1.52, weight: .bold, ink: ink)
                .padding(.top, 10)
                .overlay(alignment: .bottomLeading) {
                    Rectangle().fill(ink.opacity(0.45)).frame(height: 1.5).offset(y: 5)
                }
        } else if trimmed.hasPrefix("> ") {
            HStack(alignment: .top, spacing: 10) {
                Rectangle().fill(ink.opacity(0.55)).frame(width: 2.5)
                crtInlineText(String(trimmed.dropFirst(2)), size: baseSize, weight: .regular, ink: muted)
                    .italic()
            }
            .padding(.vertical, 2)
        } else if trimmed.hasPrefix("- [x] ") || trimmed.hasPrefix("- [X] ") {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("[×]")
                    .font(.system(size: baseSize, weight: .bold, design: .monospaced))
                    .foregroundStyle(ink)
                crtInlineText(String(trimmed.dropFirst(6)), size: baseSize, weight: .regular, ink: muted)
                    .strikethrough(true, color: muted)
            }
        } else if trimmed.hasPrefix("- [ ] ") {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("[ ]")
                    .font(.system(size: baseSize, weight: .bold, design: .monospaced))
                    .foregroundStyle(ink)
                crtInlineText(String(trimmed.dropFirst(6)), size: baseSize, weight: .regular, ink: ink)
            }
        } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("›")
                    .font(.system(size: baseSize, weight: .bold, design: .monospaced))
                    .foregroundStyle(ink)
                crtInlineText(String(trimmed.dropFirst(2)), size: baseSize, weight: .regular, ink: ink)
            }
        } else {
            crtInlineText(raw, size: baseSize, weight: .regular, ink: ink)
        }
    }

    private func crtInlineText(_ markdown: String, size: Double, weight: Font.Weight, ink: Color) -> Text {
        if let attr = try? AttributedString(
            markdown: markdown,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attr)
                .font(.system(size: size, weight: weight, design: .monospaced))
                .foregroundColor(ink)
        }
        return Text(markdown)
            .font(.system(size: size, weight: weight, design: .monospaced))
            .foregroundColor(ink)
    }

    // MARK: - Keystroke Handling (Audio + Haptics + Key Animation + Carriage/Paper Physics)

    private func handleKeystroke(_ key: String, isReturn: Bool) {
        let mode = activeMode
        activeKeyFlash = key

        // Tactile Force Touch / Trackpad haptic feedback
        if store.typewriterHapticsEnabled {
            let pattern: NSHapticFeedbackManager.FeedbackPattern = (isReturn || key == " ") ? .levelChange : .alignment
            NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
        }

        // Record printable keystrokes for live WPM calculation
        if key != "⌫" {
            let now = Date()
            keystrokeTimestamps.append(now)
            if keystrokeTimestamps.count > 600 {
                keystrokeTimestamps.removeFirst(keystrokeTimestamps.count - 600)
            }
            recomputeLiveWPM(now: now)
        }

        if isReturn {
            cursorColumn = 0
            store.typewriterColumnCount = 0

            if store.typewriterSoundEnabled {
                TypewriterSoundEngine.shared.playCarriageReturn(mode: mode, volume: store.typewriterVolume)
            }

            if mode != .amberTerminal {
                // Carriage return lever kick + paper line-feed advance bounce
                withAnimation(.spring(response: 0.24, dampingFraction: 0.68)) {
                    paperBounceOffset = mode == .classic1910s ? -11 : -6
                    carriageLeverKick = 20
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.76)) {
                        paperBounceOffset = 0
                        carriageLeverKick = 0
                    }
                }
            }
        } else {
            if key == "⌫" {
                cursorColumn = max(0, cursorColumn - 1)
                store.typewriterColumnCount = cursorColumn
            } else {
                cursorColumn += 1
                store.typewriterColumnCount = cursorColumn
                // Right-margin bell / subtle chime around column 66
                if cursorColumn == 66 && store.typewriterSoundEnabled {
                    TypewriterSoundEngine.shared.playBell(mode: mode, volume: store.typewriterVolume)
                }
            }

            if store.typewriterSoundEnabled {
                let colRatio = min(1.0, max(0.0, Double(cursorColumn) / Double(maxMarginColumn)))
                TypewriterSoundEngine.shared.playKeystroke(
                    key: key,
                    mode: mode,
                    volume: store.typewriterVolume,
                    columnRatio: colRatio
                )
            }

            if mode == .classic1910s {
                typebarStrikeAngle = Double.random(in: -14...14)
                typebarStrikeActive = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.055) {
                    typebarStrikeActive = false
                }
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.085) {
            if activeKeyFlash == key {
                activeKeyFlash = ""
            }
        }
    }

    // MARK: - Typewriter Controls Popover

    private var typewriterControlsPopover: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Typewriter Controls", systemImage: "keyboard")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(store.theme.ink)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        store.showWhimsicalControls = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(store.theme.inkMuted)
                }
                .buttonStyle(.plain)
            }

            // 3-Mode Machine Switcher
            VStack(alignment: .leading, spacing: 6) {
                Text("MACHINE & SOUND PROFILE")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(store.theme.inkMuted)

                ForEach(TypewriterMachineMode.allCases) { m in
                    let selected = activeMode == m
                    Button {
                        selectMode(m)
                    } label: {
                        HStack(spacing: 9) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(m.swatchColor)
                                .frame(width: 18, height: 18)
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(store.theme.border, lineWidth: 1))

                            VStack(alignment: .leading, spacing: 1) {
                                Text(m.displayName)
                                    .font(.caption.weight(selected ? .semibold : .regular))
                                    .foregroundStyle(store.theme.ink)
                                Text(m.acousticSubtitle)
                                    .font(.system(size: 10))
                                    .foregroundStyle(store.theme.inkMuted)
                            }
                            Spacer()
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(store.theme.accent)
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(selected ? store.theme.selection : store.theme.paper)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(selected ? store.theme.accent : store.theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            // Mechanical Audio Controls
            VStack(alignment: .leading, spacing: 8) {
                Toggle("Mechanical Sounds & Bell", isOn: $store.typewriterSoundEnabled)
                    .font(.caption)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .onChange(of: store.typewriterSoundEnabled) { _, _ in store.saveConfig() }

                Toggle("Haptic Feedback", isOn: $store.typewriterHapticsEnabled)
                    .font(.caption)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .onChange(of: store.typewriterHapticsEnabled) { _, _ in store.saveConfig() }

                if store.typewriterSoundEnabled {
                    HStack {
                        Text("Volume")
                            .font(.caption2)
                            .foregroundStyle(store.theme.inkMuted)
                        Slider(value: $store.typewriterVolume, in: 0.1...1.0)
                            .tint(store.theme.accent)
                    }

                    Button {
                        TypewriterSoundEngine.shared.playTestSample(mode: activeMode, volume: store.typewriterVolume)
                    } label: {
                        Label(
                            activeMode == .classic1910s ? "Test Brass Bell & Carriage" : "Test Sound Profile",
                            systemImage: activeMode == .classic1910s ? "bell" : "waveform"
                        )
                        .font(.caption2.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(store.theme.paper)
                        .foregroundStyle(store.theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            // Physical Typewriter Options (Platen-Lock + 1910s Silk Ribbon Ink)
            if activeMode != .amberTerminal {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Toggle("Platen-Lock Typing Mode", isOn: $platenLockEnabled)
                            .font(.caption)
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        Text("Keeps the active line anchored near the platen roller.")
                            .font(.system(size: 10))
                            .foregroundStyle(store.theme.inkMuted)
                    }

                    if activeMode == .classic1910s {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("SILK RIBBON INK")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(store.theme.inkMuted)

                            HStack(spacing: 6) {
                                ForEach(TypewriterRibbonColor.allCases) { ribbon in
                                    let selected = activeRibbonColor == ribbon
                                    Button {
                                        selectRibbonColor(ribbon)
                                    } label: {
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(ribbon.swatchColor)
                                                .frame(width: 9, height: 9)
                                                .overlay(Circle().stroke(Color.black.opacity(0.25), lineWidth: 0.6))
                                            Text(ribbon.displayName)
                                                .font(.caption2.weight(selected ? .semibold : .regular))
                                                .foregroundStyle(store.theme.ink)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 5)
                                        .background(selected ? store.theme.selection : store.theme.paper)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6)
                                                .stroke(selected ? store.theme.accent : store.theme.border, lineWidth: 1)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }

            // Terminal-specific visual options (Phosphor Presets + Scanlines)
            if activeMode == .amberTerminal {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("CRT PHOSPHOR PRESET")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(store.theme.inkMuted)

                        HStack(spacing: 5) {
                            ForEach(TerminalPhosphorPreset.allCases) { preset in
                                let selected = activePhosphor == preset
                                Button {
                                    selectPhosphor(preset)
                                } label: {
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(preset.inkColor)
                                            .frame(width: 8, height: 8)
                                        Text(preset.shortTitle)
                                            .font(.system(size: 10, weight: selected ? .semibold : .medium, design: .monospaced))
                                            .foregroundStyle(store.theme.ink)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(selected ? store.theme.selection : store.theme.paper)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(selected ? store.theme.accent : store.theme.border, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Toggle("Subtle CRT Scanlines", isOn: $crtScanlinesEnabled)
                        .font(.caption)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }
        }
        .padding(14)
        .frame(width: 288)
        .background(store.theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(store.theme.border, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.32), radius: 18, y: 6)
    }
}

private struct TrianglePointer: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Dedicated Typewriter / Terminal NSTextView Subclass (Block Cursor + Plain Paste)

private final class TypewriterNSTextView: NSTextView {
    var onTypewriterKey: ((String, Bool) -> Void)?
    var useBlockCursor: Bool = false
    var blockCursorColor: NSColor = NSColor(hex: "#FFB000")

    override func paste(_ sender: Any?) {
        pasteAsPlainText(sender)
    }

    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        let str: String? = (insertString as? String) ?? (insertString as? NSAttributedString)?.string
        if let str, !str.isEmpty {
            onTypewriterKey?(str, false)
        }
        super.insertText(insertString, replacementRange: replacementRange)
    }

    override func insertNewline(_ sender: Any?) {
        onTypewriterKey?("↩", true)
        super.insertNewline(sender)
    }

    override func deleteBackward(_ sender: Any?) {
        onTypewriterKey?("⌫", false)
        super.deleteBackward(sender)
    }

    override func insertTab(_ sender: Any?) {
        onTypewriterKey?("⇥", false)
        super.insertTab(sender)
    }

    override func drawInsertionPoint(in rect: NSRect, color: NSColor, turnedOn flag: Bool) {
        guard useBlockCursor else {
            super.drawInsertionPoint(in: rect, color: color, turnedOn: flag)
            return
        }

        let blockWidth = max(8.5, (font?.advancement(forGlyph: NSGlyph(0)).width ?? 9.5))
        var blockRect = rect
        blockRect.size.width = min(blockWidth, 12.0)

        if flag {
            NSGraphicsContext.saveGraphicsState()
            let glow = NSShadow()
            glow.shadowColor = blockCursorColor.withAlphaComponent(0.55)
            glow.shadowBlurRadius = 4.0
            glow.shadowOffset = .zero
            glow.set()
            blockCursorColor.withAlphaComponent(0.86).setFill()
            blockRect.fill()
            NSGraphicsContext.restoreGraphicsState()
        } else {
            // Clean erase region when cursor blinks off
            setNeedsDisplay(blockRect.insetBy(dx: -5, dy: -5), avoidAdditionalLayout: true)
        }
    }

    override func setNeedsDisplay(_ rect: NSRect, avoidAdditionalLayout flag: Bool) {
        if useBlockCursor {
            super.setNeedsDisplay(rect.insetBy(dx: -14, dy: -6), avoidAdditionalLayout: flag)
        } else {
            super.setNeedsDisplay(rect, avoidAdditionalLayout: flag)
        }
    }
}

// MARK: - Platen-Aware ScrollView (Clicking Empty Top Paper Margin Focuses Editor)

private final class PlatenScrollView: NSScrollView {
    override func mouseDown(with event: NSEvent) {
        if let tv = documentView as? NSTextView {
            window?.makeFirstResponder(tv)
        }
        super.mouseDown(with: event)
    }
}

// MARK: - Typewriter NSTextView Bridge (Monospace Ink + Phosphor Glow + Platen-Lock + Cursor Tracking)

private struct TypewriterTextView: NSViewRepresentable {
    @Binding var text: String
    let theme: SeekerTheme
    let mode: TypewriterMachineMode
    let fontSize: Double
    let lineSpacing: Double
    let platenLock: Bool
    let phosphorColor: NSColor
    let focusTrigger: Int
    @Binding var scrollToLine: Int?
    let onKeystroke: (String, Bool) -> Void
    let onCursorChange: (Int, Int) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = PlatenScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.postsFrameChangedNotifications = true

        let tv = TypewriterNSTextView()
        tv.delegate = context.coordinator
        tv.isRichText = true
        tv.importsGraphics = false
        tv.allowsUndo = true
        tv.usesFindBar = true
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.drawsBackground = false
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]
        tv.textContainer?.widthTracksTextView = true
        tv.textContainer?.lineFragmentPadding = 0
        tv.textContainerInset = insetForMode(mode)
        tv.onTypewriterKey = { key, isRet in
            DispatchQueue.main.async {
                context.coordinator.parent.onKeystroke(key, isRet)
            }
        }

        scrollView.documentView = tv
        context.coordinator.scrollView = scrollView
        context.coordinator.textView = tv
        context.coordinator.installFrameObserver(on: scrollView)
        applyStyling(to: tv, in: scrollView, coordinator: context.coordinator, forceSync: true)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            tv.window?.makeFirstResponder(tv)
            if context.coordinator.parent.platenLock {
                context.coordinator.updatePlatenInsetsAndAnchor(anchorNow: true)
            }
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let wasPlatenLock = context.coordinator.lastPlatenLock
        context.coordinator.parent = self
        guard let tv = scrollView.documentView as? TypewriterNSTextView else { return }

        let needsText = tv.string != text
        let key = "\(theme.id)-\(mode.rawValue)-\(fontSize)-\(lineSpacing)-\(platenLock)"
        if needsText || context.coordinator.lastStyleKey != key {
            context.coordinator.lastStyleKey = key
            applyStyling(to: tv, in: scrollView, coordinator: context.coordinator, forceSync: needsText)
        }

        if wasPlatenLock != platenLock {
            context.coordinator.lastPlatenLock = platenLock
            context.coordinator.updatePlatenInsetsAndAnchor(anchorNow: platenLock)
            if !platenLock {
                DispatchQueue.main.async {
                    tv.scrollRangeToVisible(tv.selectedRange())
                }
            }
        }

        if let targetLine = scrollToLine {
            scrollTo(line: targetLine, in: tv, coordinator: context.coordinator)
            DispatchQueue.main.async {
                scrollToLine = nil
            }
        }

        if context.coordinator.lastFocusTrigger != focusTrigger {
            context.coordinator.lastFocusTrigger = focusTrigger
            DispatchQueue.main.async { tv.window?.makeFirstResponder(tv) }
        }
    }

    private func insetForMode(_ mode: TypewriterMachineMode) -> NSSize {
        switch mode {
        case .classic1910s:
            return NSSize(width: 64, height: 34)
        case .retro1980s:
            return NSSize(width: 56, height: 32)
        case .amberTerminal:
            return NSSize(width: 8, height: 22)
        }
    }

    private func typewriterNSFont(size: CGFloat) -> NSFont {
        switch mode {
        case .classic1910s:
            return NSFont(name: "AmericanTypewriter", size: size)
                ?? NSFont(name: "Courier", size: size)
                ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        case .retro1980s:
            return NSFont(name: "Courier", size: size)
                ?? NSFont(name: "Menlo-Regular", size: size)
                ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        case .amberTerminal:
            return NSFont(name: "Menlo-Regular", size: size)
                ?? NSFont(name: "SFMono-Regular", size: size)
                ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        }
    }

    private func applyStyling(to tv: TypewriterNSTextView, in scrollView: NSScrollView, coordinator: Coordinator, forceSync: Bool) {
        coordinator.isUpdating = true
        defer { coordinator.isUpdating = false }

        let sel = tv.selectedRange()
        if forceSync { tv.string = text }

        if platenLock && mode != .amberTerminal {
            tv.textContainerInset = NSSize(width: insetForMode(mode).width, height: 10)
        } else {
            scrollView.contentInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
            tv.textContainerInset = insetForMode(mode)
        }

        tv.useBlockCursor = (mode == .amberTerminal)
        tv.blockCursorColor = phosphorColor
        tv.insertionPointColor = theme.nsInk
        tv.selectedTextAttributes = [
            .backgroundColor: theme.nsSelection,
            .foregroundColor: theme.nsInk
        ]

        let pStyle = NSMutableParagraphStyle()
        pStyle.lineHeightMultiple = CGFloat(mode == .amberTerminal ? max(1.38, lineSpacing * 0.92) : lineSpacing)
        pStyle.paragraphSpacing = CGFloat(fontSize * 0.34)

        let effectiveSize = CGFloat(max(14, mode == .amberTerminal ? fontSize - 1.5 : fontSize - 1))
        var attrs: [NSAttributedString.Key: Any] = [
            .font: typewriterNSFont(size: effectiveSize),
            .foregroundColor: theme.nsInk,
            .paragraphStyle: pStyle
        ]

        if mode == .amberTerminal {
            // Subtle phosphor bloom — crisp and ultra-legible
            let glow = NSShadow()
            glow.shadowColor = phosphorColor.withAlphaComponent(0.30)
            glow.shadowBlurRadius = 2.2
            glow.shadowOffset = .zero
            attrs[.shadow] = glow
        }

        tv.typingAttributes = attrs
        if let storage = tv.textStorage, storage.length > 0 {
            storage.beginEditing()
            storage.setAttributes(attrs, range: NSRange(location: 0, length: storage.length))
            if mode == .amberTerminal {
                Self.applyTerminalMarkdownHighlighting(
                    to: storage,
                    baseSize: effectiveSize,
                    phosphorColor: phosphorColor,
                    mutedColor: theme.nsInkMuted
                )
            }
            storage.endEditing()
        }

        let maxLoc = (tv.string as NSString).length
        let clampedLoc = min(sel.location, maxLoc)
        tv.setSelectedRange(NSRange(location: clampedLoc, length: min(sel.length, maxLoc - clampedLoc)))
        coordinator.reportCursorPosition(in: tv)

        if platenLock && mode != .amberTerminal {
            coordinator.updatePlatenInsetsAndAnchor(anchorNow: forceSync)
        }
    }

    static func applyTerminalMarkdownHighlighting(
        to storage: NSTextStorage,
        baseSize: CGFloat,
        phosphorColor: NSColor,
        mutedColor: NSColor
    ) {
        let fullText = storage.string
        let fullRange = NSRange(location: 0, length: (fullText as NSString).length)
        guard fullRange.length > 0 else { return }

        let boldFont = NSFont(name: "Menlo-Bold", size: baseSize)
            ?? NSFont.monospacedSystemFont(ofSize: baseSize, weight: .bold)
        let italicFont = NSFont(name: "Menlo-Italic", size: baseSize)
            ?? NSFontManager.shared.convert(
                NSFont.monospacedSystemFont(ofSize: baseSize, weight: .regular),
                toHaveTrait: .italicFontMask
            )
        let codeBg = phosphorColor.withAlphaComponent(0.16)

        // 1. Headings (# / ## / ###)
        if let rx = try? NSRegularExpression(pattern: #"^(#{1,3})(\s+)(.+)$"#, options: .anchorsMatchLines) {
            for m in rx.matches(in: fullText, range: fullRange) {
                let level = m.range(at: 1).length
                let scale: CGFloat = level == 1 ? 1.32 : (level == 2 ? 1.18 : 1.08)
                let hFont = NSFont(name: "Menlo-Bold", size: baseSize * scale)
                    ?? NSFont.monospacedSystemFont(ofSize: baseSize * scale, weight: .bold)
                storage.addAttribute(.font, value: hFont, range: m.range)
                storage.addAttribute(.foregroundColor, value: mutedColor, range: m.range(at: 1))
                let brightGlow = NSShadow()
                brightGlow.shadowColor = phosphorColor.withAlphaComponent(0.50)
                brightGlow.shadowBlurRadius = 3.8
                brightGlow.shadowOffset = .zero
                storage.addAttribute(.shadow, value: brightGlow, range: m.range(at: 3))
            }
        }

        // 2. Blockquotes (> ...)
        if let rx = try? NSRegularExpression(pattern: #"^(\s*>\s?)(.*)$"#, options: .anchorsMatchLines) {
            for m in rx.matches(in: fullText, range: fullRange) {
                storage.addAttribute(.foregroundColor, value: mutedColor, range: m.range)
                storage.addAttribute(.font, value: italicFont, range: m.range(at: 2))
            }
        }

        // 3. Lists & Checkboxes (- [ ] / - [x] / - / * / 1.)
        if let rx = try? NSRegularExpression(pattern: #"^(\s*(?:[-*+]\s+\[[ xX]\]|[-*+]|\d+\.)\s+)"#, options: .anchorsMatchLines) {
            for m in rx.matches(in: fullText, range: fullRange) {
                storage.addAttribute(.font, value: boldFont, range: m.range(at: 1))
                storage.addAttribute(.foregroundColor, value: phosphorColor, range: m.range(at: 1))
            }
        }

        // 4. Bold (**text**)
        if let rx = try? NSRegularExpression(pattern: #"(\*\*)([^\*\n]+)(\*\*)"#) {
            for m in rx.matches(in: fullText, range: fullRange) {
                storage.addAttribute(.foregroundColor, value: mutedColor, range: m.range(at: 1))
                storage.addAttribute(.font, value: boldFont, range: m.range(at: 2))
                storage.addAttribute(.foregroundColor, value: mutedColor, range: m.range(at: 3))
            }
        }

        // 5. Italic (*text*)
        if let rx = try? NSRegularExpression(pattern: #"(?<!\*)(\*)([^\*\n]+)(\*)(?!\*)"#) {
            for m in rx.matches(in: fullText, range: fullRange) {
                storage.addAttribute(.foregroundColor, value: mutedColor, range: m.range(at: 1))
                storage.addAttribute(.font, value: italicFont, range: m.range(at: 2))
                storage.addAttribute(.foregroundColor, value: mutedColor, range: m.range(at: 3))
            }
        }

        // 6. Inline Code (`code`)
        if let rx = try? NSRegularExpression(pattern: #"(`)([^`\n]+)(`)"#) {
            for m in rx.matches(in: fullText, range: fullRange) {
                storage.addAttribute(.backgroundColor, value: codeBg, range: m.range)
                storage.addAttribute(.foregroundColor, value: mutedColor, range: m.range(at: 1))
                storage.addAttribute(.foregroundColor, value: mutedColor, range: m.range(at: 3))
            }
        }

        // 7. Markdown Links ([label](url))
        if let rx = try? NSRegularExpression(pattern: #"(\[)([^\]\n]+)(\]\([^\)\n]+\))"#) {
            for m in rx.matches(in: fullText, range: fullRange) {
                storage.addAttribute(.foregroundColor, value: mutedColor, range: m.range(at: 1))
                storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: m.range(at: 2))
                storage.addAttribute(.foregroundColor, value: mutedColor, range: m.range(at: 3))
            }
        }
    }

    private func scrollTo(line targetLine: Int, in textView: NSTextView, coordinator: Coordinator) {
        let lines = textView.string.components(separatedBy: .newlines)
        var offset = 0
        for (i, line) in lines.enumerated() {
            if i == targetLine {
                let range = NSRange(location: offset, length: 0)
                textView.setSelectedRange(range)
                if platenLock && mode != .amberTerminal {
                    coordinator.anchorCursorToPlaten()
                } else {
                    textView.scrollRangeToVisible(range)
                }
                textView.window?.makeFirstResponder(textView)
                return
            }
            offset += (line as NSString).length + 1
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: TypewriterTextView
        weak var scrollView: NSScrollView?
        weak var textView: TypewriterNSTextView?
        var isUpdating = false
        var lastStyleKey = ""
        var lastFocusTrigger = -1
        var lastPlatenLock = false
        private var frameObserver: NSObjectProtocol?
        private let platenAnchorFromBottom: CGFloat = 62

        init(_ parent: TypewriterTextView) {
            self.parent = parent
            self.lastPlatenLock = parent.platenLock
        }

        deinit {
            if let frameObserver {
                NotificationCenter.default.removeObserver(frameObserver)
            }
        }

        func installFrameObserver(on scrollView: NSScrollView) {
            frameObserver = NotificationCenter.default.addObserver(
                forName: NSView.frameDidChangeNotification,
                object: scrollView,
                queue: .main
            ) { [weak self] _ in
                guard let self, self.parent.platenLock, self.parent.mode != .amberTerminal else { return }
                self.updatePlatenInsetsAndAnchor(anchorNow: true)
            }
        }

        func updatePlatenInsetsAndAnchor(anchorNow: Bool) {
            guard let scrollView, let tv = textView else { return }

            if parent.platenLock && parent.mode != .amberTerminal {
                let visibleH = scrollView.bounds.height
                guard visibleH > 80 else { return }
                let approxLineH = max(20, CGFloat(parent.fontSize) * CGFloat(parent.lineSpacing))
                let topPad = max(28, visibleH - platenAnchorFromBottom - approxLineH)
                let newInsets = NSEdgeInsets(top: topPad, left: 0, bottom: platenAnchorFromBottom, right: 0)
                if abs(scrollView.contentInsets.top - newInsets.top) > 0.5 ||
                    abs(scrollView.contentInsets.bottom - newInsets.bottom) > 0.5 {
                    scrollView.contentInsets = newInsets
                }
                let hInset = parent.insetForMode(parent.mode).width
                if tv.textContainerInset.width != hInset || tv.textContainerInset.height != 10 {
                    tv.textContainerInset = NSSize(width: hInset, height: 10)
                }
                if anchorNow {
                    DispatchQueue.main.async { [weak self] in
                        self?.anchorCursorToPlaten()
                    }
                }
            } else {
                scrollView.contentInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
                tv.textContainerInset = parent.insetForMode(parent.mode)
            }
        }

        func anchorCursorToPlaten() {
            guard parent.platenLock,
                  parent.mode != .amberTerminal,
                  NSEvent.pressedMouseButtons == 0,
                  let scrollView,
                  let tv = textView,
                  let layoutManager = tv.layoutManager,
                  let textContainer = tv.textContainer else { return }

            let visibleH = scrollView.bounds.height
            guard visibleH > 80 else { return }

            layoutManager.ensureLayout(for: textContainer)

            let nsLen = (tv.string as NSString).length
            let selLoc = min(tv.selectedRange().location, nsLen)

            let caretRectInContainer: NSRect
            if nsLen == 0 {
                caretRectInContainer = layoutManager.extraLineFragmentRect
            } else if selLoc == nsLen,
                      let lastChar = tv.string.last,
                      lastChar == "\n" || lastChar == "\r" {
                let extra = layoutManager.extraLineFragmentRect
                caretRectInContainer = extra.height > 0
                    ? extra
                    : layoutManager.lineFragmentUsedRect(forGlyphAt: max(0, layoutManager.numberOfGlyphs - 1), effectiveRange: nil)
            } else {
                let charIdx = min(selLoc, max(0, nsLen - 1))
                let glyphIdx = layoutManager.glyphIndexForCharacter(at: charIdx)
                if glyphIdx < layoutManager.numberOfGlyphs {
                    caretRectInContainer = layoutManager.lineFragmentUsedRect(forGlyphAt: glyphIdx, effectiveRange: nil)
                } else {
                    caretRectInContainer = layoutManager.extraLineFragmentRect
                }
            }

            let caretBottomY = caretRectInContainer.maxY + tv.textContainerOrigin.y
            let topPad = scrollView.contentInsets.top
            let bottomPad = scrollView.contentInsets.bottom
            let minY = -topPad
            let maxY = max(minY, tv.frame.height + bottomPad - visibleH)
            let desiredY = caretBottomY - (visibleH - platenAnchorFromBottom)
            let clampedY = min(max(desiredY, minY), maxY)

            let clipView = scrollView.contentView
            if abs(clipView.bounds.origin.y - clampedY) > 0.5 {
                clipView.scroll(to: NSPoint(x: 0, y: clampedY))
                scrollView.reflectScrolledClipView(clipView)
            }
        }

        func textDidChange(_ notification: Notification) {
            guard !isUpdating, let tv = notification.object as? NSTextView else { return }
            parent.text = tv.string
            if parent.mode == .amberTerminal, let storage = tv.textStorage, storage.length > 0 {
                let savedSel = tv.selectedRange()
                let effectiveSize = CGFloat(max(14, parent.fontSize - 1.5))
                let baseAttrs = tv.typingAttributes
                isUpdating = true
                storage.beginEditing()
                storage.setAttributes(baseAttrs, range: NSRange(location: 0, length: storage.length))
                TypewriterTextView.applyTerminalMarkdownHighlighting(
                    to: storage,
                    baseSize: effectiveSize,
                    phosphorColor: parent.phosphorColor,
                    mutedColor: parent.theme.nsInkMuted
                )
                storage.endEditing()
                tv.typingAttributes = baseAttrs
                let maxLoc = (tv.string as NSString).length
                tv.setSelectedRange(NSRange(location: min(savedSel.location, maxLoc), length: min(savedSel.length, max(0, maxLoc - min(savedSel.location, maxLoc)))))
                isUpdating = false
            }
            reportCursorPosition(in: tv)
            if parent.platenLock && parent.mode != .amberTerminal {
                DispatchQueue.main.async { [weak self] in
                    self?.anchorCursorToPlaten()
                }
            }
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard !isUpdating, let tv = notification.object as? NSTextView else { return }
            reportCursorPosition(in: tv)
        }

        func reportCursorPosition(in tv: NSTextView) {
            let ns = tv.string as NSString
            let loc = min(tv.selectedRange().location, ns.length)
            let prefix = ns.substring(to: loc)
            let lines = prefix.components(separatedBy: "\n")
            let lineNum = max(1, lines.count)
            let colNum = lines.last?.count ?? 0
            DispatchQueue.main.async { [weak self] in
                self?.parent.onCursorChange(lineNum, colNum)
            }
        }
    }
}

// MARK: - Shared Compact Control Button Style (Used by InteractiveBookView)

struct CompactWhimsicalButtonStyle: ButtonStyle {
    let theme: SeekerTheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(configuration.isPressed ? theme.selection : theme.paper)
            .foregroundStyle(theme.ink)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.border, lineWidth: 1))
    }
}
