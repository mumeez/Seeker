import SwiftUI
import AppKit
import AVFoundation

// MARK: - Procedural Mechanical Typewriter Sound Engine (AVAudioEngine)

final class TypewriterSoundEngine {
    static let shared = TypewriterSoundEngine()

    private let engine = AVAudioEngine()
    private let playerPool: [AVAudioPlayerNode]
    private var poolIndex = 0
    private let format: AVAudioFormat

    private let classicKeyBuffers: [AVAudioPCMBuffer]
    private let retroKeyBuffers: [AVAudioPCMBuffer]
    private let spaceBuffer: AVAudioPCMBuffer
    private let backspaceBuffer: AVAudioPCMBuffer
    private let bellBuffer: AVAudioPCMBuffer
    private let carriageReturnBuffer: AVAudioPCMBuffer

    private var isStarted = false

    private init() {
        let sampleRate = 44100.0
        let fmt = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        self.format = fmt

        // Pool of 6 player nodes so rapid typing overlaps cleanly without clipping
        var nodes: [AVAudioPlayerNode] = []
        for _ in 0..<6 {
            let n = AVAudioPlayerNode()
            engine.attach(n)
            engine.connect(n, to: engine.mainMixerNode, format: fmt)
            nodes.append(n)
        }
        self.playerPool = nodes

        // Pre-synthesize slightly pitch-varied key clacks for natural mechanical feel
        self.classicKeyBuffers = [0.94, 1.0, 1.07, 1.13].map {
            Self.makeKeyClackBuffer(format: fmt, pitchScale: $0, isRetro: false)
        }
        self.retroKeyBuffers = [0.96, 1.0, 1.05, 1.10].map {
            Self.makeKeyClackBuffer(format: fmt, pitchScale: $0, isRetro: true)
        }
        self.spaceBuffer = Self.makeSpacebarBuffer(format: fmt)
        self.backspaceBuffer = Self.makeBackspaceBuffer(format: fmt)
        self.bellBuffer = Self.makeBellBuffer(format: fmt)
        self.carriageReturnBuffer = Self.makeCarriageReturnBuffer(format: fmt)
    }

    private func ensureStarted() {
        guard !isStarted else { return }
        do {
            try engine.start()
            isStarted = true
        } catch {
            // Silently ignore audio device errors
        }
    }

    private func play(_ buffer: AVAudioPCMBuffer, volume: Float) {
        ensureStarted()
        guard isStarted else { return }
        let node = playerPool[poolIndex % playerPool.count]
        poolIndex = (poolIndex + 1) % playerPool.count
        node.volume = volume
        node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !node.isPlaying {
            node.play()
        }
    }

    func playKeystroke(key: String, model: TypewriterModel, volume: Double) {
        let vol = Float(min(max(volume, 0.05), 1.0))
        if key == " " {
            play(spaceBuffer, volume: vol * 0.85)
        } else if key == "⌫" {
            play(backspaceBuffer, volume: vol * 0.7)
        } else {
            let bank = model == .classic1910s ? classicKeyBuffers : retroKeyBuffers
            if let buf = bank.randomElement() {
                play(buf, volume: vol * 0.85)
            }
        }
    }

    func playBell(volume: Double) {
        let vol = Float(min(max(volume, 0.05), 1.0))
        play(bellBuffer, volume: vol * 0.75)
    }

    func playCarriageReturn(volume: Double) {
        let vol = Float(min(max(volume, 0.05), 1.0))
        play(bellBuffer, volume: vol * 0.65)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) { [weak self] in
            guard let self else { return }
            self.play(self.carriageReturnBuffer, volume: vol * 0.8)
        }
    }

    // MARK: - PCM Synthesis Helpers

    private static func makeKeyClackBuffer(format: AVAudioFormat, pitchScale: Double, isRetro: Bool) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        let duration = isRetro ? 0.032 : 0.044
        let count = AVAudioFrameCount(sr * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
        buffer.frameLength = count
        guard let ch = buffer.floatChannelData?[0] else { return buffer }

        let baseFreq = (isRetro ? 1950.0 : 1250.0) * pitchScale
        let bodyFreq = (isRetro ? 360.0 : 210.0) * pitchScale
        var seed: UInt64 = UInt64(pitchScale * 100_000) &+ (isRetro ? 7919 : 104729)

        for i in 0..<Int(count) {
            let t = Double(i) / sr
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let noise = Double(Int64(bitPattern: seed) >> 33) / Double(Int32.max)

            // Initial metallic striker click + damped body thump
            let clickEnv = exp(-t * (isRetro ? 240.0 : 175.0))
            let bodyEnv = exp(-t * (isRetro ? 140.0 : 95.0))
            let strike = sin(2.0 * .pi * baseFreq * t) * 0.45 + noise * 0.55
            let body = sin(2.0 * .pi * bodyFreq * t) * 0.48

            // Secondary platen impact bounce ~10ms later on 1910s mechanical typebar
            let bounceT = max(0.0, t - 0.011)
            let bounce = (!isRetro && t > 0.011)
                ? exp(-bounceT * 210.0) * (noise * 0.32 + sin(2.0 * .pi * 920.0 * bounceT) * 0.25)
                : 0.0

            let sample = (strike * clickEnv * 0.65) + (body * bodyEnv * 0.5) + bounce
            ch[i] = Float(max(-0.95, min(0.95, sample)))
        }
        return buffer
    }

    private static func makeSpacebarBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        let count = AVAudioFrameCount(sr * 0.055)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
        buffer.frameLength = count
        guard let ch = buffer.floatChannelData?[0] else { return buffer }

        var seed: UInt64 = 424242
        for i in 0..<Int(count) {
            let t = Double(i) / sr
            seed = seed &* 6364136223846793005 &+ 1
            let noise = Double(Int64(bitPattern: seed) >> 33) / Double(Int32.max)
            let env = exp(-t * 88.0)
            let thud = sin(2.0 * .pi * 145.0 * t) * 0.6 + sin(2.0 * .pi * 310.0 * t) * 0.25 + noise * 0.28
            ch[i] = Float(max(-0.95, min(0.95, thud * env * 0.85)))
        }
        return buffer
    }

    private static func makeBackspaceBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        let count = AVAudioFrameCount(sr * 0.028)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
        buffer.frameLength = count
        guard let ch = buffer.floatChannelData?[0] else { return buffer }

        var seed: UInt64 = 98765
        for i in 0..<Int(count) {
            let t = Double(i) / sr
            seed = seed &* 6364136223846793005 &+ 1
            let noise = Double(Int64(bitPattern: seed) >> 33) / Double(Int32.max)
            let env = exp(-t * 210.0)
            let sample = (sin(2.0 * .pi * 1680.0 * t) * 0.4 + noise * 0.6) * env * 0.7
            ch[i] = Float(max(-0.95, min(0.95, sample)))
        }
        return buffer
    }

    private static func makeBellBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        let duration = 0.72
        let count = AVAudioFrameCount(sr * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
        buffer.frameLength = count
        guard let ch = buffer.floatChannelData?[0] else { return buffer }

        for i in 0..<Int(count) {
            let t = Double(i) / sr
            let attack = min(1.0, t / 0.0025)
            // Classic brass typewriter bell partials
            let p1 = sin(2.0 * .pi * 2340.0 * t) * exp(-t * 5.8) * 0.55
            let p2 = sin(2.0 * .pi * 4710.0 * t) * exp(-t * 9.5) * 0.28
            let p3 = sin(2.0 * .pi * 7120.0 * t) * exp(-t * 15.0) * 0.14
            let sample = (p1 + p2 + p3) * attack * 0.85
            ch[i] = Float(max(-0.95, min(0.95, sample)))
        }
        return buffer
    }

    private static func makeCarriageReturnBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate
        let duration = 0.24
        let count = AVAudioFrameCount(sr * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
        buffer.frameLength = count
        guard let ch = buffer.floatChannelData?[0] else { return buffer }

        var seed: UInt64 = 13371337
        for i in 0..<Int(count) {
            let t = Double(i) / sr
            seed = seed &* 6364136223846793005 &+ 1
            let noise = Double(Int64(bitPattern: seed) >> 33) / Double(Int32.max)
            // Mechanical ratchet zip + end stop clunk
            let ratchet = (0.5 + 0.5 * sin(2.0 * .pi * 58.0 * t)) * exp(-t * 5.2) * (noise * 0.35 + sin(2.0 * .pi * 880.0 * t) * 0.15)
            let stopT = max(0.0, t - 0.185)
            let stopClunk = t > 0.185
                ? exp(-stopT * 95.0) * (sin(2.0 * .pi * 165.0 * stopT) * 0.55 + noise * 0.35)
                : 0.0
            let sample = ratchet * 0.55 + stopClunk * 0.75
            ch[i] = Float(max(-0.95, min(0.95, sample)))
        }
        return buffer
    }
}

// MARK: - Mechanical Typewriter Editor View (1910s Black & 1980s Retro Cream)

struct TypewriterView: View {
    @Bindable var store: SeekerStore
    @State private var paperBounceOffset: CGFloat = 0
    @State private var activeKeyFlash: String = ""
    @State private var typebarStrikeActive: Bool = false

    private var model: TypewriterModel { store.typewriterModel }

    var body: some View {
        ZStack {
            // Desk backdrop
            model.deskColor.ignoresSafeArea()
            RadialGradient(
                colors: [Color.white.opacity(0.06), Color.clear, Color.black.opacity(0.45)],
                center: .center,
                startRadius: 80,
                endRadius: 680
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Paper Sheet feeding upward out of the typewriter platen
                GeometryReader { geo in
                    let sheetWidth = min(max(store.columnWidth + 72, 540), geo.size.width - 64)
                    HStack {
                        Spacer(minLength: 0)
                        paperSheet(width: sheetWidth)
                            .offset(y: paperBounceOffset)
                        Spacer(minLength: 0)
                    }
                    .padding(.top, 26)
                }

                // Mechanical Typewriter Body (Platen + Bail + Chassis + Animated Keyboard)
                if model == .classic1910s {
                    classic1910sChassis
                } else {
                    retro1980sChassis
                }
            }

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
                .zIndex(20)
            }
        }
    }

    // MARK: - Paper Sheet Feeding Through Platen

    private func paperSheet(width: CGFloat) -> some View {
        ZStack {
            // Cotton bond paper sheet
            UnevenRoundedRectangle(
                topLeadingRadius: 3,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 3
            )
            .fill(model.paperColor)
            .shadow(color: Color.black.opacity(0.42), radius: 18, x: 0, y: 6)

            // Subtle red left margin guideline on 1910s bond paper
            if model == .classic1910s {
                HStack {
                    Rectangle()
                        .fill(Color(hex: "#B54A42").opacity(0.16))
                        .frame(width: 1)
                        .padding(.leading, 44)
                    Spacer()
                }
                .allowsHitTesting(false)
            }

            // Crisp paper top edge shadow + bottom platen shadow
            VStack {
                LinearGradient(
                    colors: [Color.black.opacity(0.05), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 12)
                Spacer()
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.16)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 20)
            }
            .allowsHitTesting(false)

            // Typewriter Editor Canvas
            TypewriterTextView(
                text: Binding(
                    get: { store.editorText },
                    set: { store.editorDidChange($0) }
                ),
                theme: model.asSeekerTheme,
                fontSize: store.fontSize,
                lineSpacing: store.lineSpacing,
                focusTrigger: store.editorFocusTrigger,
                scrollToLine: $store.scrollToLineTrigger,
                isRetro: model == .retro1980s,
                onKeystroke: handleKeystroke
            )
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .frame(width: width)
    }

    // MARK: - 1910s Classic Black Cast-Iron Typewriter

    private var classic1910sChassis: some View {
        VStack(spacing: 0) {
            // Platen Roller + Chrome Knobs + Paper Bail
            HStack(spacing: 0) {
                // Left knurled platen knob
                RoundedRectangle(cornerRadius: 4)
                    .fill(LinearGradient(colors: [Color(hex: "#4A4C4F"), Color(hex: "#1B1C1E"), Color(hex: "#383A3D")], startPoint: .top, endPoint: .bottom))
                    .frame(width: 24, height: 22)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.white.opacity(0.25), lineWidth: 0.8))

                Rectangle()
                    .fill(Color(hex: "#9DA3AD"))
                    .frame(width: 12, height: 6)

                // Dark vulcanized rubber platen roller + chrome paper bail
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(LinearGradient(
                            colors: [Color(hex: "#2D2E30"), Color(hex: "#151618"), Color(hex: "#0A0A0B")],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                        .frame(height: 24)
                        .shadow(color: Color.black.opacity(0.55), radius: 5, y: 3)

                    // Chrome paper bail bar & rubber rollers
                    HStack {
                        Spacer()
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(hex: "#202124"))
                            .frame(width: 14, height: 10)
                        Spacer()
                        Spacer()
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(hex: "#202124"))
                            .frame(width: 14, height: 10)
                        Spacer()
                    }
                    .overlay(
                        Rectangle()
                            .fill(LinearGradient(colors: [Color(hex: "#E5E8EC"), Color(hex: "#8E949E")], startPoint: .top, endPoint: .bottom))
                            .frame(height: 2.5)
                    )
                    .padding(.horizontal, 18)

                    // Typebar strike indicator at center printing point
                    if typebarStrikeActive {
                        Rectangle()
                            .fill(LinearGradient(colors: [Color(hex: "#E6E8EB"), Color(hex: "#7A7E85")], startPoint: .top, endPoint: .bottom))
                            .frame(width: 5, height: 22)
                            .offset(y: -4)
                            .transition(.opacity)
                    }
                }
                .frame(maxWidth: 680)

                Rectangle()
                    .fill(Color(hex: "#9DA3AD"))
                    .frame(width: 12, height: 6)

                // Right knurled platen knob
                RoundedRectangle(cornerRadius: 4)
                    .fill(LinearGradient(colors: [Color(hex: "#4A4C4F"), Color(hex: "#1B1C1E"), Color(hex: "#383A3D")], startPoint: .top, endPoint: .bottom))
                    .frame(width: 24, height: 22)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.white.opacity(0.25), lineWidth: 0.8))
            }
            .padding(.horizontal, 24)
            .zIndex(2)

            // Glossy Cast-Iron Black Chassis with Gold Pinstripe & Round Keys
            VStack(spacing: 8) {
                // Gold nameplate ribbon
                HStack {
                    Spacer()
                    Text(model.badgeText)
                        .font(.system(size: 9.5, weight: .semibold, design: .serif))
                        .tracking(2.8)
                        .foregroundStyle(Color(hex: "#DFB864"))
                    Spacer()
                }
                .padding(.top, 7)

                // Gold pinstripe divider
                Rectangle()
                    .fill(LinearGradient(
                        colors: [Color.clear, Color(hex: "#C9A14A").opacity(0.75), Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    ))
                    .frame(height: 1)
                    .padding(.horizontal, 44)

                // Classic 1910s Round Glass-Rimmed Mechanical Keys
                VStack(spacing: 5) {
                    classicKeyRow(["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P"])
                    classicKeyRow(["A", "S", "D", "F", "G", "H", "J", "K", "L", ";"])
                        .padding(.leading, 12)
                    classicKeyRow(["Z", "X", "C", "V", "B", "N", "M", ",", ".", "/"])
                        .padding(.leading, 24)

                    // Spacebar
                    RoundedRectangle(cornerRadius: 5)
                        .fill(LinearGradient(
                            colors: activeKeyFlash == " "
                                ? [Color(hex: "#161616"), Color(hex: "#0D0D0D")]
                                : [Color(hex: "#2D2E30"), Color(hex: "#141517")],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                        .frame(width: 220, height: 15)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color(hex: "#7E838C").opacity(0.55), lineWidth: 1))
                        .offset(y: activeKeyFlash == " " ? 2 : 0)
                        .padding(.top, 2)
                }
                .padding(.bottom, 12)
            }
            .frame(maxWidth: 740)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: 16,
                    bottomLeadingRadius: 10,
                    bottomTrailingRadius: 10,
                    topTrailingRadius: 16
                )
                .fill(LinearGradient(
                    colors: [Color(hex: "#242528"), Color(hex: "#121315"), Color(hex: "#0A0A0C")],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 16,
                        bottomLeadingRadius: 10,
                        bottomTrailingRadius: 10,
                        topTrailingRadius: 16
                    )
                    .stroke(Color(hex: "#C9A14A").opacity(0.28), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.6), radius: 14, y: -2)
            )
            .padding(.horizontal, 24)
            .padding(.bottom, 48)
        }
    }

    private func classicKeyRow(_ keys: [String]) -> some View {
        HStack(spacing: 8) {
            ForEach(keys, id: \.self) { label in
                let pressed = activeKeyFlash.uppercased() == label
                ZStack {
                    Circle()
                        .fill(LinearGradient(
                            colors: [Color(hex: "#D2D6DC"), Color(hex: "#7B8088")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                        .frame(width: 24, height: 24)
                    Circle()
                        .fill(pressed ? Color(hex: "#322A1E") : Color(hex: "#19191B"))
                        .frame(width: 19, height: 19)
                    Text(label)
                        .font(.system(size: 9, weight: .bold, design: .serif))
                        .foregroundStyle(Color(hex: "#EFE7D2"))
                }
                .offset(y: pressed ? 2.5 : 0)
                .shadow(color: Color.black.opacity(pressed ? 0.15 : 0.45), radius: pressed ? 1 : 2, y: pressed ? 0 : 2)
            }
        }
    }

    // MARK: - 1980s Retro Cream / Classic Mac-Inspired Typewriter

    private var retro1980sChassis: some View {
        VStack(spacing: 0) {
            // Smoked Acrylic Paper Guide + Platen Strip
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(LinearGradient(
                        colors: [Color(hex: "#CFCAB8"), Color(hex: "#B5AF9B")],
                        startPoint: .top,
                        endPoint: .bottom
                    ))
                    .frame(height: 16)

                // Smoked translucent paper bail
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(hex: "#2C2E32").opacity(0.45))
                    .frame(height: 8)
                    .padding(.horizontal, 32)
            }
            .frame(maxWidth: 700)
            .padding(.horizontal, 28)

            // Putty / Classic Mac Beige Sculpted Shell
            VStack(spacing: 8) {
                // Top bezel: badge + retro green/amber LCD status strip + cooling vents
                HStack(spacing: 12) {
                    HStack(spacing: 5) {
                        // Retro rainbow stripe accent
                        VStack(spacing: 1) {
                            Color(hex: "#61BB46").frame(width: 10, height: 2)
                            Color(hex: "#FDB827").frame(width: 10, height: 2)
                            Color(hex: "#F5821F").frame(width: 10, height: 2)
                            Color(hex: "#E03A3E").frame(width: 10, height: 2)
                            Color(hex: "#009DDC").frame(width: 10, height: 2)
                        }
                        Text(model.badgeText)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1.2)
                            .foregroundStyle(Color(hex: "#45423A"))
                    }

                    Spacer()

                    // Recessed green phosphor LCD status strip
                    let lineCount = max(1, store.editorText.components(separatedBy: .newlines).count)
                    HStack(spacing: 10) {
                        Circle()
                            .fill(Color(hex: "#4AF626"))
                            .frame(width: 5, height: 5)
                            .shadow(color: Color(hex: "#4AF626").opacity(0.8), radius: 3)
                        Text("READY  LN:\(String(format: "%02d", lineCount))  COL:\(String(format: "%02d", store.typewriterColumnCount))")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(Color(hex: "#73F76A"))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color(hex: "#182118"))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(hex: "#8F8A7B"), lineWidth: 1))

                    Spacer()

                    // Retro molded vent slots
                    HStack(spacing: 3) {
                        ForEach(0..<6, id: \.self) { _ in
                            Capsule()
                                .fill(Color(hex: "#9E9887"))
                                .frame(width: 3, height: 12)
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 9)

                // Sculpted 1980s Trapezoidal Keycaps
                VStack(spacing: 5) {
                    retroKeyRow(["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "⌫"])
                    retroKeyRow(["A", "S", "D", "F", "G", "H", "J", "K", "L", ";", "↩"])
                    retroKeyRow(["Z", "X", "C", "V", "B", "N", "M", ",", ".", "/"])

                    // Retro Spacebar
                    RoundedRectangle(cornerRadius: 4)
                        .fill(LinearGradient(
                            colors: activeKeyFlash == " "
                                ? [Color(hex: "#C7C2B0"), Color(hex: "#B5B09D")]
                                : [Color(hex: "#EFECE0"), Color(hex: "#D6D1BF")],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                        .frame(width: 240, height: 16)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(hex: "#A8A290"), lineWidth: 1))
                        .offset(y: activeKeyFlash == " " ? 2 : 0)
                        .padding(.top, 1)
                }
                .padding(.bottom, 12)
            }
            .frame(maxWidth: 740)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: 10,
                    bottomLeadingRadius: 12,
                    bottomTrailingRadius: 12,
                    topTrailingRadius: 10
                )
                .fill(LinearGradient(
                    colors: [Color(hex: "#E6E2D3"), Color(hex: "#D6D1C0"), Color(hex: "#C5BFAE")],
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 10,
                        bottomLeadingRadius: 12,
                        bottomTrailingRadius: 12,
                        topTrailingRadius: 10
                    )
                    .stroke(Color(hex: "#A39D8B"), lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.45), radius: 14, y: -2)
            )
            .padding(.horizontal, 24)
            .padding(.bottom, 48)
        }
    }

    private func retroKeyRow(_ keys: [String]) -> some View {
        HStack(spacing: 5) {
            ForEach(keys, id: \.self) { label in
                let pressed = activeKeyFlash.uppercased() == label
                let isReturn = label == "↩"
                let isBackspace = label == "⌫"
                let fillTop: Color = isReturn
                    ? Color(hex: "#E66A2C")
                    : (isBackspace ? Color(hex: "#8E8B80") : Color(hex: "#F2EFE4"))
                let fillBottom: Color = isReturn
                    ? Color(hex: "#C24E19")
                    : (isBackspace ? Color(hex: "#737066") : Color(hex: "#D9D4C3"))
                let textCol: Color = (isReturn || isBackspace) ? .white : Color(hex: "#383630")

                RoundedRectangle(cornerRadius: 4)
                    .fill(LinearGradient(colors: [fillTop, fillBottom], startPoint: .top, endPoint: .bottom))
                    .frame(width: isReturn ? 44 : (isBackspace ? 34 : 26), height: 22)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.black.opacity(0.22), lineWidth: 0.8)
                    )
                    .overlay(
                        Text(label)
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(textCol)
                    )
                    .offset(y: pressed ? 2 : 0)
                    .shadow(color: Color.black.opacity(pressed ? 0.1 : 0.25), radius: pressed ? 0.5 : 1.5, y: pressed ? 0 : 1.5)
            }
        }
    }

    // MARK: - Keystroke Handling (Audio + Key Animation + Paper Feed Bounce)

    private func handleKeystroke(_ key: String, isReturn: Bool) {
        activeKeyFlash = key
        if isReturn {
            store.typewriterColumnCount = 0
            if store.typewriterSoundEnabled {
                TypewriterSoundEngine.shared.playCarriageReturn(volume: store.typewriterVolume)
            }
            withAnimation(.spring(response: 0.22, dampingFraction: 0.65)) {
                paperBounceOffset = -10
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.72)) {
                    paperBounceOffset = 0
                }
            }
        } else {
            if key == "⌫" {
                store.typewriterColumnCount = max(0, store.typewriterColumnCount - 1)
            } else {
                store.typewriterColumnCount += 1
                // Classic right-margin bell ding around column 64!
                if store.typewriterColumnCount == 64 && store.typewriterSoundEnabled {
                    TypewriterSoundEngine.shared.playBell(volume: store.typewriterVolume)
                }
            }
            if store.typewriterSoundEnabled {
                TypewriterSoundEngine.shared.playKeystroke(key: key, model: model, volume: store.typewriterVolume)
            }
            typebarStrikeActive = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.055) {
                typebarStrikeActive = false
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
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

            // Machine Model Switcher
            VStack(alignment: .leading, spacing: 6) {
                Text("MACHINE")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(store.theme.inkMuted)
                ForEach(TypewriterModel.allCases) { m in
                    let selected = store.typewriterModel == m
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            store.typewriterModel = m
                            store.saveConfig()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(m == .classic1910s ? Color(hex: "#18191B") : Color(hex: "#DFDACB"))
                                .frame(width: 18, height: 14)
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(store.theme.border, lineWidth: 1))
                            Text(m.displayName)
                                .font(.caption.weight(selected ? .semibold : .regular))
                                .foregroundStyle(store.theme.ink)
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

                if store.typewriterSoundEnabled {
                    HStack {
                        Text("Volume")
                            .font(.caption2)
                            .foregroundStyle(store.theme.inkMuted)
                        Slider(value: $store.typewriterVolume, in: 0.1...1.0)
                            .tint(store.theme.accent)
                    }

                    Button {
                        TypewriterSoundEngine.shared.playCarriageReturn(volume: store.typewriterVolume)
                    } label: {
                        Label("Test Carriage Bell", systemImage: "bell")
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
        }
        .padding(14)
        .frame(width: 268)
        .background(store.theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(store.theme.border, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.28), radius: 16, y: 6)
    }
}

// MARK: - Typewriter NSTextView Bridge (Monospace Ink + Live Keystroke Hook)

private struct TypewriterTextView: NSViewRepresentable {
    @Binding var text: String
    let theme: SeekerTheme
    let fontSize: Double
    let lineSpacing: Double
    let focusTrigger: Int
    @Binding var scrollToLine: Int?
    let isRetro: Bool
    let onKeystroke: (String, Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let tv = SeekerNSTextView()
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
        tv.textContainerInset = NSSize(width: 48, height: 34)
        tv.onTypewriterKey = { key, isRet in
            DispatchQueue.main.async {
                context.coordinator.parent.onKeystroke(key, isRet)
            }
        }

        scrollView.documentView = tv
        context.coordinator.textView = tv
        applyStyling(to: tv, coordinator: context.coordinator, forceSync: true)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            tv.window?.makeFirstResponder(tv)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let tv = scrollView.documentView as? SeekerNSTextView else { return }

        let needsText = tv.string != text
        let key = "\(theme.id)-\(isRetro)-\(fontSize)-\(lineSpacing)"
        if needsText || context.coordinator.lastStyleKey != key {
            context.coordinator.lastStyleKey = key
            applyStyling(to: tv, coordinator: context.coordinator, forceSync: needsText)
        }

        if context.coordinator.lastFocusTrigger != focusTrigger {
            context.coordinator.lastFocusTrigger = focusTrigger
            DispatchQueue.main.async { tv.window?.makeFirstResponder(tv) }
        }
    }

    private func typewriterNSFont(size: CGFloat) -> NSFont {
        if isRetro {
            return NSFont(name: "Courier", size: size)
                ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        } else {
            return NSFont(name: "AmericanTypewriter", size: size)
                ?? NSFont(name: "Courier", size: size)
                ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        }
    }

    private func applyStyling(to tv: NSTextView, coordinator: Coordinator, forceSync: Bool) {
        coordinator.isUpdating = true
        defer { coordinator.isUpdating = false }

        let sel = tv.selectedRange()
        if forceSync { tv.string = text }

        tv.insertionPointColor = theme.nsInk
        tv.selectedTextAttributes = [
            .backgroundColor: theme.nsSelection,
            .foregroundColor: theme.nsInk
        ]

        let pStyle = NSMutableParagraphStyle()
        pStyle.lineHeightMultiple = CGFloat(lineSpacing)
        pStyle.paragraphSpacing = CGFloat(fontSize * 0.35)

        let attrs: [NSAttributedString.Key: Any] = [
            .font: typewriterNSFont(size: CGFloat(max(14, fontSize - 1))),
            .foregroundColor: theme.nsInk,
            .paragraphStyle: pStyle
        ]
        tv.typingAttributes = attrs
        if let storage = tv.textStorage, storage.length > 0 {
            storage.beginEditing()
            storage.setAttributes(attrs, range: NSRange(location: 0, length: storage.length))
            storage.endEditing()
        }

        let maxLoc = (tv.string as NSString).length
        let clampedLoc = min(sel.location, maxLoc)
        tv.setSelectedRange(NSRange(location: clampedLoc, length: min(sel.length, maxLoc - clampedLoc)))
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: TypewriterTextView
        weak var textView: NSTextView?
        var isUpdating = false
        var lastStyleKey = ""
        var lastFocusTrigger = -1

        init(_ parent: TypewriterTextView) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard !isUpdating, let tv = notification.object as? NSTextView else { return }
            parent.text = tv.string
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
