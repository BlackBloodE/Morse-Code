import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var player = MorsePlayer()

    var body: some View {
        TabView {
            Tab("電鍵", systemImage: "light.beacon.max") {
                NavigationStack {
                    MorseKeyView(player: player)
                }
            }

            Tab("自然語言", systemImage: "character.bubble") {
                NavigationStack {
                    LanguageTranslatorView(player: player)
                }
            }
        }
        .overlay {
            if player.isScreenLit {
                ZStack {
                    Color.white.ignoresSafeArea()
                    if let overlayText = player.overlayText, !overlayText.isEmpty {
                        Text(overlayText)
                            .font(.largeTitle.bold())
                            .foregroundStyle(.black)
                            .multilineTextAlignment(.center)
                            .padding(32)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                player.stop()
            }
        }
    }
}
