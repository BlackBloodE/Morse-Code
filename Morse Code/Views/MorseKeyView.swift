import SwiftUI

struct MorseKeyView: View {
    let player: MorsePlayer
    @State private var language = LocalLanguageService()
    @State private var rawCode = ""
    @State private var output = SignalOutput.screen
    @State private var wpm = 12.0
    @State private var showConvertedText = true
    @State private var useLocalLLM = false
    @State private var targetLanguage = NaturalLanguageTarget.system
    @State private var naturalText = ""
    @State private var errorMessage: String?
    @State private var pressStartedAt: Date?
    @State private var gapTask: Task<Void, Never>?
    @State private var showSettings = false

    private var decodedText: String {
        MorseCodec.decode(rawCode)
    }

    private var displayText: String? {
        guard showConvertedText else { return nil }
        return naturalText.isEmpty ? decodedText : naturalText
    }

    var body: some View {
        GeometryReader { proxy in
            let keySize = min(proxy.size.width - 48, min(max(180, proxy.size.height - 260), 360))

            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()

                VStack(spacing: 18) {
                    statusCard
                    Spacer(minLength: 0)
                    keyButton
                        .frame(width: keySize, height: keySize)
                    Spacer(minLength: 0)
                    quickActions
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
        }
        .navigationTitle("電鍵")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("輸出與轉譯", systemImage: "gearshape") {
                    showSettings = true
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            settingsSheet
        }
        .onChange(of: rawCode) { _, _ in naturalText = "" }
        .onDisappear { cancelAutomaticGap() }
        .alert("無法轉譯", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("好") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(rawCode.isEmpty ? "等待輸入" : rawCode)
                .font(.title2.monospaced().weight(.semibold))
                .foregroundStyle(rawCode.isEmpty ? .secondary : .primary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .textSelection(.enabled)

            if showConvertedText, !decodedText.isEmpty {
                Text(naturalText.isEmpty ? decodedText : naturalText)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .textSelection(.enabled)
            } else if rawCode.isEmpty {
                Text("按住電鍵開始發報")
                    .font(.body)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .padding(16)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 22))
    }

    private var keyButton: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let isPressed = pressStartedAt != nil

            ZStack {
                RoundedRectangle(cornerRadius: width * 0.09)
                    .fill(.thinMaterial)
                    .frame(width: width * 0.88, height: height * 0.26)
                    .overlay {
                        RoundedRectangle(cornerRadius: width * 0.09)
                            .stroke(
                                LinearGradient(
                                    colors: [.cyan.opacity(0.75), .blue.opacity(0.18)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                    }
                    .shadow(color: .cyan.opacity(0.16), radius: 24, y: 12)
                    .position(x: width * 0.5, y: height * 0.68)

                RoundedRectangle(cornerRadius: width * 0.025)
                    .fill(Color.primary.opacity(0.16))
                    .frame(width: width * 0.16, height: height * 0.16)
                    .position(x: width * 0.30, y: height * 0.58)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.34), Color(white: 0.08)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: width * 0.55, height: height * 0.075)
                    .overlay {
                        Capsule()
                            .stroke(.white.opacity(0.16), lineWidth: 1)
                    }
                    .rotationEffect(.degrees(isPressed ? 7 : -7), anchor: .leading)
                    .position(x: width * 0.56, y: height * 0.46)
                    .shadow(color: .black.opacity(0.24), radius: 8, y: 6)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [.cyan.opacity(0.95), .blue],
                            center: .topLeading,
                            startRadius: 0,
                            endRadius: width * 0.13
                        )
                    )
                    .frame(width: width * 0.24)
                    .overlay {
                        Circle()
                            .stroke(.white.opacity(0.45), lineWidth: 2)
                            .padding(3)
                    }
                    .shadow(color: .cyan.opacity(isPressed ? 0.7 : 0.32), radius: isPressed ? 24 : 14)
                    .position(
                        x: width * 0.80,
                        y: height * (isPressed ? 0.47 : 0.34)
                    )

                Circle()
                    .fill(Color(white: 0.12))
                    .frame(width: width * 0.12)
                    .overlay {
                        Circle()
                            .stroke(.cyan.opacity(0.55), lineWidth: 2)
                            .padding(4)
                    }
                    .position(x: width * 0.30, y: height * 0.49)

                VStack(spacing: height * 0.025) {
                    Capsule()
                        .fill(isPressed ? Color.cyan : Color.secondary.opacity(0.38))
                        .frame(width: width * 0.12, height: height * 0.025)
                        .shadow(color: .cyan.opacity(isPressed ? 0.8 : 0), radius: 10)
                    Capsule()
                        .fill(Color.primary.opacity(0.2))
                        .frame(width: width * 0.08, height: height * 0.035)
                }
                .position(x: width * 0.75, y: height * 0.61)

                VStack(spacing: 4) {
                    Text(isPressed ? "發報中" : "按住發報")
                        .font(.headline)
                    Text("短按 ·   長按 —")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                .position(x: width * 0.5, y: height * 0.88)
            }
            .animation(.snappy(duration: 0.16), value: isPressed)
            .contentShape(RoundedRectangle(cornerRadius: width * 0.12))
            .gesture(keyGesture)
            .accessibilityLabel("摩斯電鍵")
            .accessibilityHint("短按輸入點，長按輸入劃")
            .accessibilityAction(named: "輸入點") { appendSymbol(".") }
            .accessibilityAction(named: "輸入劃") { appendSymbol("-") }
        }
    }

    private var quickActions: some View {
        HStack(spacing: 10) {
            compactButton("字母", systemImage: "textformat") {
                cancelAutomaticGap()
                appendLetterGap()
            }
            compactButton("單字", systemImage: "space") {
                cancelAutomaticGap()
                appendWordGap()
            }
            compactButton("刪除", systemImage: "delete.left") {
                cancelAutomaticGap()
                if !rawCode.isEmpty { rawCode.removeLast() }
            }
            compactButton("清除", systemImage: "trash", role: .destructive) {
                cancelAutomaticGap()
                rawCode = ""
            }
        }
    }

    private func compactButton(
        _ title: String,
        systemImage: String,
        role: ButtonRole? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(role: role, action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.body.weight(.semibold))
                Text(title)
                    .font(.caption2)
            }
            .frame(maxWidth: .infinity, minHeight: 42)
        }
        .buttonStyle(.bordered)
    }

    private var settingsSheet: some View {
        NavigationStack {
            Form {
                Section("顯示") {
                    Toggle("顯示轉換後文字", isOn: $showConvertedText)
                }

                Section("輸出與播放") {
                    SignalControls(
                        player: player,
                        output: $output,
                        wpm: $wpm,
                        code: rawCode,
                        displayText: displayText
                    )
                }

                Section("自然語言") {
                    Toggle("使用本地 LLM", isOn: $useLocalLLM)
                        .onChange(of: useLocalLLM) { _, _ in naturalText = "" }

                    if useLocalLLM {
                        Label(
                            language.availabilityMessage,
                            systemImage: language.isAvailable ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                        )
                        .font(.footnote)
                        .foregroundStyle(language.isAvailable ? Color.green : Color.secondary)

                        Picker("目標語言", selection: $targetLanguage) {
                            ForEach(NaturalLanguageTarget.allCases) { target in
                                Text(target.rawValue).tag(target)
                            }
                        }

                        Button {
                            Task { await renderNaturalLanguage() }
                        } label: {
                            if language.isProcessing {
                                ProgressView().frame(maxWidth: .infinity)
                            } else {
                                Text("轉成自然語言").frame(maxWidth: .infinity)
                            }
                        }
                        .disabled(decodedText.isEmpty || decodedText.contains("�") || language.isProcessing)
                    }
                }
            }
            .navigationTitle("輸出與轉譯")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showSettings = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var keyGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { _ in
                guard pressStartedAt == nil else { return }
                cancelAutomaticGap()
                pressStartedAt = Date()
                player.overlayText = displayText
                player.beginManualSignal(output: output)
            }
            .onEnded { _ in
                guard let start = pressStartedAt else { return }
                player.endManualSignal(output: output)
                let duration = Date().timeIntervalSince(start)
                let symbol: Character = duration < MorseTiming.unitDuration(wpm: wpm) * 2 ? "." : "-"
                appendSymbol(symbol)
                pressStartedAt = nil
                scheduleAutomaticGap()
            }
    }

    private func appendSymbol(_ symbol: Character) {
        rawCode.append(symbol)
    }

    private func appendLetterGap() {
        guard let last = rawCode.last, last == "." || last == "-" else { return }
        rawCode.append(" ")
    }

    private func appendWordGap() {
        let trimmed = rawCode.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.last != "/" else { return }
        rawCode = trimmed + " / "
    }

    private func scheduleAutomaticGap() {
        cancelAutomaticGap()
        let unit = MorseTiming.unitDuration(wpm: wpm)
        gapTask = Task { @MainActor in
            do {
                try await Task.sleep(for: .seconds(unit * 3))
                appendLetterGap()
                try await Task.sleep(for: .seconds(unit * 4))
                appendWordGap()
            } catch {
                return
            }
        }
    }

    private func cancelAutomaticGap() {
        gapTask?.cancel()
        gapTask = nil
    }

    private func renderNaturalLanguage() async {
        errorMessage = nil
        do {
            naturalText = try await language.naturalLanguage(from: decodedText, target: targetLanguage)
        } catch {
            naturalText = ""
            errorMessage = error.localizedDescription
        }
    }
}
