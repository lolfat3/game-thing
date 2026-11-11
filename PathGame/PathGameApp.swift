import SwiftUI
import SpriteKit

// MARK: - App entry

@main
struct PathGameApp: App {
    @StateObject private var state = GameState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }
}

// MARK: - Shared game state

/// Progress, navigation and admin tweaks. Owns the single GameScene so
/// SwiftUI redraws never recreate it.
final class GameState: ObservableObject {
    enum Screen { case menu, game }

    static let secretCode = "lolfat3"
    private static let unlockedKey = "unlockedLevelCount"

    // Navigation
    @Published var screen: Screen = .menu
    @Published var showSettings = false

    // Progress
    @Published private(set) var levelIndex = 0
    /// How many levels are playable (always at least 1).
    @Published private(set) var unlockedCount: Int
    @Published private(set) var levelComplete = false
    @Published private(set) var deaths = 0

    // Admin tweaks (live for the current app session)
    @Published var adminUnlocked = false
    @Published var godMode = false
    /// 1 = normal speed, lower = slow motion (affects player and enemies).
    @Published var timeScale: Double = 1.0
    /// Multiplier on enemy speed only.
    @Published var enemySpeedScale: Double = 1.0
    @Published var showEnemyPaths = true

    let scene: GameScene

    init() {
        let saved = UserDefaults.standard.integer(forKey: GameState.unlockedKey)
        unlockedCount = min(max(saved, 1), Level.all.count)
        scene = GameScene(size: Level.boardSize)
        scene.state = self
    }

    var level: Level { Level.all[levelIndex] }
    var isLastLevel: Bool { levelIndex >= Level.all.count - 1 }
    /// The scene stops the clock while a menu sheet is covering it.
    var isPaused: Bool { showSettings }
    /// Level the big "Play" button should open.
    var continueIndex: Int { min(unlockedCount, Level.all.count) - 1 }

    // MARK: Actions

    func play(_ index: Int) {
        guard Level.all.indices.contains(index) else { return }
        levelIndex = index
        levelComplete = false
        deaths = 0
        scene.load(Level.all[index])
        screen = .game
    }

    func restart() {
        levelComplete = false
        scene.restart()
    }

    func nextLevel() {
        if isLastLevel {
            levelComplete = false
            screen = .menu
        } else {
            play(levelIndex + 1)
        }
    }

    func backToMenu() {
        levelComplete = false
        screen = .menu
    }

    /// Called by the scene when the player reaches the exit.
    func levelCompleted() {
        unlock(upTo: levelIndex + 2)
        levelComplete = true
    }

    /// Called by the scene when an enemy catches the player.
    func registerDeath() {
        deaths += 1
    }

    // MARK: Admin actions

    /// Counts the current level as beaten and moves on.
    func skipLevel() {
        unlock(upTo: levelIndex + 2)
        if isLastLevel {
            play(0)
        } else {
            play(levelIndex + 1)
        }
    }

    func resetProgress() {
        unlockedCount = 1
        UserDefaults.standard.set(1, forKey: GameState.unlockedKey)
        if screen == .game {
            play(0)
        } else {
            levelIndex = 0
        }
    }

    private func unlock(upTo count: Int) {
        let clamped = min(count, Level.all.count)
        guard clamped > unlockedCount else { return }
        unlockedCount = clamped
        UserDefaults.standard.set(clamped, forKey: GameState.unlockedKey)
    }
}
