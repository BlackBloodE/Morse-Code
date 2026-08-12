import SwiftUI

struct MorseKeyView: View {
    let player: MorsePlayer
    @State private var language = LocalLanguageService()
    @State private var rawCode = ""
    @State private var output = SignalOutput.torch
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
            let ringSize = min(width, height) * 0.70
            let isPressed = pressStartedAt != nil

            VStack(spacing: height * 0.04) {
                ZStack {
                    Circle()
                        .fill(.thinMaterial)
                        .overlay {
                            Circle()
                                .fill(Color.cyan.opacity(isPressed ? 0.14 : 0.06))
                        }
                        .overlay {
                            Circle()
                                .stroke(Color.white.opacity(0.46), lineWidth: 1.5)
                        }

                    Circle()
                        .trim(from: 0.05, to: 0.34)
                        .stroke(
                            Color.cyan.opacity(isPressed ? 1 : 0.72),
                            style: StrokeStyle(lineWidth: ringSize * 0.055, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-24))
                        .scaleEffect(isPressed ? 1.12 : 1)

                    Circle()
                        .trim(from: 0.57, to: 0.73)
                        .stroke(
                            Color.cyan.opacity(isPressed ? 1 : 0.72),
                            style: StrokeStyle(lineWidth: ringSize * 0.055, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-24))
                        .scaleEffect(isPressed ? 1.12 : 1)

                    Circle()
                        .fill(isPressed ? Color.white : Color.cyan)
                        .frame(width: ringSize * 0.24, height: ringSize * 0.24)
                        .overlay {
                            Circle()
                                .fill(Color.white.opacity(isPressed ? 0.92 : 0.28))
                                .padding(ringSize * 0.055)
                        }
                        .shadow(
                            color: .cyan.opacity(isPressed ? 0.95 : 0.55),
                            radius: isPressed ? ringSize * 0.16 : ringSize * 0.09
                        )

                    if isPressed {
                        Circle()
                            .stroke(Color.cyan.opacity(0.28), lineWidth: 2)
                            .scaleEffect(1.28)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .frame(width: ringSize, height: ringSize)
                .shadow(
                    color: .cyan.opacity(isPressed ? 0.28 : 0.10),
                    radius: isPressed ? ringSize * 0.22 : ringSize * 0.12
                )
                .offset(y: isPressed ? 5 : 0)

                VStack(spacing: 4) {
                    Text(isPressed ? "發報中" : "按住發報")
                        .font(.headline)
                    HStack(spacing: 12) {
                        Label("短按", systemImage: "circle.fill")
                        Label("長按", systemImage: "minus")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .symbolRenderingMode(.monochrome)
                    .labelStyle(.titleAndIcon)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("短按輸入點，長按輸入劃")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.snappy(duration: 0.16), value: isPressed)
            .contentShape(Rectangle())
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
            .onChanged { value in
                guard pressStartedAt == nil else { return }
                cancelAutomaticGap()
                pressStartedAt = value.time
                player.overlayText = displayText
                player.beginManualSignal(output: output)
            }
            .onEnded { value in
                guard let start = pressStartedAt else { return }
                player.endManualSignal(output: output)
                let duration = value.time.timeIntervalSince(start)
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
