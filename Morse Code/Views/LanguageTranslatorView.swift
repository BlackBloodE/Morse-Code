import SwiftUI

private enum TranslationDirection: String, CaseIterable, Identifiable {
    case encode = "文字轉摩斯碼"
    case decode = "摩斯碼轉文字"

    var id: Self { self }
}

struct LanguageTranslatorView: View {
    let player: MorsePlayer
    @State private var language = LocalLanguageService()
    @State private var direction = TranslationDirection.encode
    @State private var strategy = MorseTextStrategy.english
    @State private var targetLanguage = NaturalLanguageTarget.system
    @State private var input = ""
    @State private var convertedText = ""
    @State private var sourceCode = ""
    @State private var naturalText = ""
    @State private var showConvertedText = true
    @State private var useLocalLLM = false
    @State private var output = SignalOutput.screen
    @State private var wpm = 12.0
    @State private var errorMessage: String?
    @FocusState private var inputFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Picker("轉換方向", selection: $direction) {
                    ForEach(TranslationDirection.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: direction) { _, _ in resetResults() }

                Toggle("使用本地 LLM", isOn: $useLocalLLM)
                    .onChange(of: useLocalLLM) { _, _ in resetResults() }

                if useLocalLLM {
                    modelStatus
                }

                if direction == .encode, useLocalLLM {
                    Picker("轉換方式", selection: $strategy) {
                        ForEach(MorseTextStrategy.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if direction == .decode, useLocalLLM {
                    Picker("目標語言", selection: $targetLanguage) {
                        ForEach(NaturalLanguageTarget.allCases) { target in
                            Text(target.rawValue).tag(target)
                        }
                    }
                }

                inputEditor

                if direction == .decode {
                    morseKeyboard
                }

                Toggle("顯示轉換後文字", isOn: $showConvertedText)

                Button {
                    Task { await convert() }
                } label: {
                    if language.isProcessing {
                        ProgressView().frame(maxWidth: .infinity)
                    } else {
                        Text("轉換").frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || language.isProcessing)

                if !sourceCode.isEmpty {
                    resultView
                    SignalControls(
                        player: player,
                        output: $output,
                        wpm: $wpm,
                        code: sourceCode,
                        displayText: showConvertedText ? displayText : nil
                    )
                }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("自然語言")
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { inputFocused = false }
            }
        }
        .alert("無法轉換", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("好") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var modelStatus: some View {
        Label(
            language.availabilityMessage,
            systemImage: language.isAvailable ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
        )
        .font(.footnote)
        .foregroundStyle(language.isAvailable ? Color.green : Color.secondary)
    }

    private var inputEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(direction == .encode ? "自然語言" : "摩斯源碼")
                .font(.headline)
            TextEditor(text: $input)
                .focused($inputFocused)
                .font(direction == .decode ? .body.monospaced() : .body)
                .frame(minHeight: 120)
                .padding(8)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
                .textInputAutocapitalization(direction == .decode ? .never : .sentences)
                .autocorrectionDisabled(direction == .decode)
        }
    }

    private var morseKeyboard: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 10) {
            Button("點  ·") { input.append(".") }
                .frame(maxWidth: .infinity)
            Button("劃  —") { input.append("-") }
                .frame(maxWidth: .infinity)
            Button("字母") {
                if input.last == "." || input.last == "-" { input.append(" ") }
            }
            .frame(maxWidth: .infinity)
            Button("單字") {
                let trimmed = input.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty, trimmed.last != "/" { input = trimmed + " / " }
            }
            .frame(maxWidth: .infinity)
            Button("刪除", systemImage: "delete.left") {
                if !input.isEmpty { input.removeLast() }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
    }

    private var resultView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("摩斯源碼")
                .font(.headline)
            Text(sourceCode)
                .font(.body.monospaced())
                .textSelection(.enabled)

            if showConvertedText {
                if !convertedText.isEmpty {
                    Text(direction == .encode ? (useLocalLLM ? strategy.rawValue : "原始文字") : "逐字解碼")
                        .font(.headline)
                    Text(convertedText)
                        .textSelection(.enabled)
                }
                if !naturalText.isEmpty {
                    Text("自然語言")
                        .font(.headline)
                    Text(naturalText)
                        .textSelection(.enabled)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
    }

    private var displayText: String? {
        direction == .encode ? convertedText : (naturalText.isEmpty ? convertedText : naturalText)
    }

    private func convert() async {
        inputFocused = false
        errorMessage = nil
        switch direction {
        case .encode:
            await encodeInput()
        case .decode:
            await decodeInput()
        }
    }

    private func encodeInput() async {
        do {
            let prepared: String
            if MorseCodec.unsupportedCharacters(in: input).isEmpty {
                prepared = input
            } else if useLocalLLM {
                prepared = try await language.prepareForMorse(input, strategy: strategy)
            } else {
                throw LocalLanguageError.unavailable("輸入含有國際摩斯碼不支援的字元，請開啟本地 LLM 轉成英文或拼音。")
            }

            let unsupported = MorseCodec.unsupportedCharacters(in: prepared)
            guard unsupported.isEmpty else {
                errorMessage = "轉換結果含有無法編碼的字元：\(String(unsupported))"
                return
            }
            convertedText = prepared
            naturalText = ""
            sourceCode = MorseCodec.encode(prepared)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func decodeInput() async {
        sourceCode = MorseCodec.normalize(input).trimmingCharacters(in: .whitespacesAndNewlines)
        convertedText = MorseCodec.decode(sourceCode)
        guard !convertedText.isEmpty else { return }
        guard !convertedText.contains("�") else {
            naturalText = ""
            errorMessage = "摩斯源碼含有無法辨識的組合。"
            return
        }
        guard useLocalLLM else {
            naturalText = ""
            return
        }

        do {
            naturalText = try await language.naturalLanguage(from: convertedText, target: targetLanguage)
        } catch {
            naturalText = ""
            errorMessage = "已完成逐字解碼，但自然語言轉譯不可用：\(error.localizedDescription)"
        }
    }

    private func resetResults() {
        convertedText = ""
        sourceCode = ""
        naturalText = ""
        errorMessage = nil
        player.stop()
    }
}
