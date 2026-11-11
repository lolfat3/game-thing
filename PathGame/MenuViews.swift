import SwiftUI
import SpriteKit

enum Theme {
    static let background = Color(red: 0.05, green: 0.06, blue: 0.11)
    static let panel = Color(red: 0.11, green: 0.13, blue: 0.21)
    static let accent = Color(red: 0.45, green: 0.90, blue: 1.00)
    static let exit = Color(red: 0.35, green: 0.95, blue: 0.50)
}

// MARK: - Root

struct RootView: View {
    @EnvironmentObject private var state: GameState

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            switch state.screen {
            case .menu:
                MenuView()
            case .game:
                GameView()
            }
        }
        .tint(Theme.accent)
        .sheet(isPresented: $state.showSettings) {
            SettingsView()
                .environmentObject(state)
                .preferredColorScheme(.dark)
        }
    }
}

// MARK: - Main menu

struct MenuView: View {
    @EnvironmentObject private var state: GameState

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 5)

    private var playTitle: String {
        state.unlockedCount > 1 ? "Continue  ·  Level \(state.continueIndex + 1)" : "Play"
    }

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            VStack(spacing: 8) {
                Text(verbatim: "PATH GAME")
                    .font(.system(size: 46, weight: .black, design: .rounded))
                    .foregroundColor(Theme.accent)
                Text(verbatim: "Freeze time. Draw your way out.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Button {
                state.play(state.continueIndex)
            } label: {
                Text(verbatim: playTitle)
                    .font(.title3.weight(.bold))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 16))
            }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(Level.all.indices, id: \.self) { index in
                    levelButton(index)
                }
            }

            Spacer()

            Button {
                state.showSettings = true
            } label: {
                Label("Settings", systemImage: "gearshape.fill")
                    .font(.headline)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 20)
            }
        }
        .padding(24)
        .frame(maxWidth: 520)
    }

    private func levelButton(_ index: Int) -> some View {
        let locked = index >= state.unlockedCount
        return Button {
            state.play(index)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Theme.panel)
                if locked {
                    Image(systemName: "lock.fill")
                        .foregroundColor(.secondary)
                } else {
                    Text(verbatim: "\(index + 1)")
                        .font(.title3.weight(.bold))
                        .foregroundColor(.white)
                }
            }
            .aspectRatio(1, contentMode: .fit)
        }
        .disabled(locked)
        .opacity(locked ? 0.55 : 1)
    }
}

// MARK: - In-game screen

struct GameView: View {
    @EnvironmentObject private var state: GameState

    var body: some View {
        VStack(spacing: 0) {
            hud

            SpriteView(scene: state.scene)
                .aspectRatio(Level.boardSize.width / Level.boardSize.height, contentMode: .fit)
                .overlay {
                    if state.levelComplete {
                        LevelCompleteOverlay()
                    }
                }

            Spacer(minLength: 0)
        }
    }

    private var hud: some View {
        HStack(spacing: 18) {
            Button {
                state.backToMenu()
            } label: {
                Image(systemName: "chevron.left")
            }

            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: "LEVEL \(state.levelIndex + 1)")
                    .font(.caption.weight(.bold))
                    .foregroundColor(.secondary)
                Text(verbatim: state.level.name)
                    .font(.headline)
                    .foregroundColor(.white)
            }

            Spacer()

            if state.godMode {
                Text(verbatim: "GOD")
                    .font(.caption.weight(.heavy))
                    .foregroundColor(.black)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.yellow, in: Capsule())
            }

            Label {
                Text(verbatim: "\(state.deaths)")
            } icon: {
                Image(systemName: "xmark.circle")
            }
            .font(.subheadline.monospacedDigit())
            .foregroundColor(.secondary)

            Button {
                state.restart()
            } label: {
                Image(systemName: "arrow.counterclockwise")
            }

            Button {
                state.showSettings = true
            } label: {
                Image(systemName: state.adminUnlocked ? "wrench.and.screwdriver.fill" : "gearshape.fill")
            }
        }
        .font(.title3)
        .padding(.horizontal, 16)
        .frame(height: 52)
    }
}

struct LevelCompleteOverlay: View {
    @EnvironmentObject private var state: GameState

    private var title: String { state.isLastLevel ? "YOU ESCAPED!" : "LEVEL CLEAR" }
    private var subtitle: String {
        if state.isLastLevel { return "That was the last level. Nice." }
        return state.deaths == 0 ? "Flawless." : "Deaths: \(state.deaths)"
    }
    private var nextTitle: String { state.isLastLevel ? "Back to menu" : "Next level" }

    var body: some View {
        ZStack {
            Color.black.opacity(0.5)

            VStack(spacing: 14) {
                Text(verbatim: title)
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundColor(Theme.exit)
                Text(verbatim: subtitle)
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Button {
                    state.nextLevel()
                } label: {
                    Text(verbatim: nextTitle)
                        .font(.headline)
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.exit, in: RoundedRectangle(cornerRadius: 12))
                }

                Button {
                    state.restart()
                } label: {
                    Text(verbatim: "Replay")
                        .font(.subheadline)
                        .padding(.vertical, 6)
                }
            }
            .padding(24)
            .frame(maxWidth: 280)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 20))
        }
    }
}

// MARK: - Settings (also where the secret code goes)

struct SettingsView: View {
    @EnvironmentObject private var state: GameState
    @State private var code = ""
    @State private var showAdmin = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("Hold near your dot to freeze time and draw a path.", systemImage: "hand.draw.fill")
                    Label("Let go to unfreeze and follow the line.", systemImage: "play.fill")
                    Label("Touch again any time to freeze and redraw.", systemImage: "arrow.triangle.branch")
                    Label("Reach the green exit. Don't touch anything red.", systemImage: "flag.checkered")
                } header: {
                    Text(verbatim: "How to play")
                }

                Section {
                    Text(verbatim: "\(state.unlockedCount) of \(Level.all.count) levels unlocked")
                        .foregroundColor(.secondary)
                } header: {
                    Text(verbatim: "Progress")
                }

                Section {
                    TextField("Enter code", text: $code)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .submitLabel(.done)
                        .onChange(of: code) { newValue in
                            checkCode(newValue)
                        }

                    if state.adminUnlocked {
                        NavigationLink {
                            AdminPanel()
                        } label: {
                            Label("Admin Panel", systemImage: "wrench.and.screwdriver.fill")
                        }
                    }
                } header: {
                    Text(verbatim: "Code")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        state.showSettings = false
                    }
                }
            }
            .navigationDestination(isPresented: $showAdmin) {
                AdminPanel()
            }
        }
    }

    private func checkCode(_ value: String) {
        let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard cleaned == GameState.secretCode else { return }
        code = ""
        state.adminUnlocked = true
        showAdmin = true
    }
}
