import SwiftUI

struct SignalControls: View {
    @Bindable var player: MorsePlayer
    @Binding var output: SignalOutput
    @Binding var wpm: Double
    let code: String
    let displayText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("輸出方式", selection: $output) {
                ForEach(SignalOutput.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Toggle("CW 電報音（700 Hz）", isOn: $player.soundEnabled)

            HStack {
                Text("速度")
                Slider(value: $wpm, in: 5...30, step: 1)
                Text("\(Int(wpm)) WPM")
                    .monospacedDigit()
                    .frame(width: 62, alignment: .trailing)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
                Button("播放", systemImage: "play.fill") {
                    player.play(code, output: output, wpm: wpm, displayText: displayText)
                }
                .frame(maxWidth: .infinity)
                .buttonStyle(.borderedProminent)
                .disabled(code.isEmpty || player.isPlaying)

                Button(player.isPaused ? "繼續" : "暫停", systemImage: player.isPaused ? "playpause.fill" : "pause.fill") {
                    player.togglePause()
                }
                .frame(maxWidth: .infinity)
                .buttonStyle(.bordered)
                .disabled(!player.isPlaying)

                Button("停止", systemImage: "stop.fill") {
                    player.stop()
                }
                .frame(maxWidth: .infinity)
                .buttonStyle(.bordered)
                .disabled(!player.isPlaying)
            }

            Text("閃爍光線可能使部分使用者感到不適。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .alert("無法輸出", isPresented: Binding(
            get: { player.errorMessage != nil },
            set: { if !$0 { player.errorMessage = nil } }
        )) {
            Button("好") { player.errorMessage = nil }
        } message: {
            Text(player.errorMessage ?? "")
        }
    }
}
