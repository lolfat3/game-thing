import SwiftUI

/// Hidden cheat/debug panel. Opened by typing the secret code in Settings.
/// Every control writes straight into GameState, which the scene reads each
/// frame, so changes apply immediately.
struct AdminPanel: View {
    @EnvironmentObject private var state: GameState
    @State private var confirmReset = false

    private var slowMoLabel: String {
        "Slow-mo: \(Int((state.timeScale * 100).rounded()))% game speed"
    }

    private var enemySpeedLabel: String {
        String(format: "Enemy speed: %.2fx", state.enemySpeedScale)
    }

    var body: some View {
        Form {
            Section {
                Button {
                    state.skipLevel()
                    state.showSettings = false
                } label: {
                    Label("Skip level", systemImage: "forward.end.fill")
                }
            } header: {
                Text(verbatim: "Current level")
            }

            Section {
                Toggle("God mode", isOn: $state.godMode)
                Toggle("Show enemy paths", isOn: $state.showEnemyPaths)
            } header: {
                Text(verbatim: "Cheats")
            }

            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: slowMoLabel)
                    Slider(value: $state.timeScale, in: 0.1...1.0, step: 0.05)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: enemySpeedLabel)
                    Slider(value: $state.enemySpeedScale, in: 0.25...3.0, step: 0.05)
                }
                Button {
                    state.timeScale = 1.0
                    state.enemySpeedScale = 1.0
                } label: {
                    Text(verbatim: "Reset speeds")
                }
            } header: {
                Text(verbatim: "Speed")
            }

            Section {
                ForEach(Level.all.indices, id: \.self) { index in
                    Button {
                        state.play(index)
                        state.showSettings = false
                    } label: {
                        HStack {
                            Text(verbatim: "\(index + 1). \(Level.all[index].name)")
                                .foregroundColor(.primary)
                            Spacer()
                            if state.screen == .game && state.levelIndex == index {
                                Image(systemName: "location.fill")
                            }
                        }
                    }
                }
            } header: {
                Text(verbatim: "Level select")
            }

            Section {
                Button(role: .destructive) {
                    confirmReset = true
                } label: {
                    Label("Reset progress", systemImage: "trash")
                }
            }
        }
        .navigationTitle("Admin Panel")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Reset all progress?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) {
                state.resetProgress()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(verbatim: "Every level except the first gets locked again.")
        }
    }
}
