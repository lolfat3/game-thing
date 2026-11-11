# Path Game

A top-down iOS puzzle/dodge game built with Swift + SpriteKit (SwiftUI shell). No art assets, just shapes.

- Enemies walk fixed paths (looping or ping-pong).
- **Hold a finger near your dot → time freezes.** Draw a line, let go, and you follow it at constant speed.
- Touch again mid-run to freeze time and redraw from where you are.
- Reach the green exit to win. Touch an enemy and the level restarts.
- 10 levels, defined as plain data in `PathGame/Levels.swift`.

## Getting the .ipa (no Mac needed)

Every push builds an **unsigned** `.ipa` on a GitHub Actions macOS runner.

1. Open the repo's **Actions** tab → **Build unsigned IPA**.
2. Click the newest run with a green check (or hit **Run workflow** to start one).
3. Scroll to **Artifacts** and download **PathGame-unsigned-ipa**.
4. Unzip it — GitHub wraps artifacts in a zip — to get `PathGame.ipa`.
5. Open `PathGame.ipa` in SideStore (**My Apps → +**) to sign and install it.

## Project layout

| File | What it does |
| --- | --- |
| `project.yml` | XcodeGen spec (bundle ID `com.lolfat3.pathgame`, iOS 16+, iPhone + iPad) |
| `PathGame/PathGameApp.swift` | App entry + `GameState` (progress, navigation, admin tweaks) |
| `PathGame/GameScene.swift` | SpriteKit scene: drawing, time freeze, movement, collisions |
| `PathGame/PathFollower.swift` | Polyline follower used by the player and the enemies |
| `PathGame/Levels.swift` | Level data model + the 10 levels |
| `PathGame/MenuViews.swift` | Menu, in-game HUD, settings |
| `PathGame/AdminPanel.swift` | Admin panel |
| `.github/workflows/build.yml` | CI: xcodegen → unsigned Release build → `.ipa` artifact |

## Adding a level

Append a `Level(...)` to `Level.all` in `PathGame/Levels.swift`. The board is always 400 × 800 units, origin bottom-left:

```swift
Level(
    name: "My Level",
    start: p(200, 90),
    exit: p(200, 710),
    enemies: [
        EnemySpec(path: [p(60, 400), p(340, 400)], mode: .pingPong, speed: 120),
    ],
    walls: [wall(0, 250, 180, 24)]
)
```

## Building locally (if you ever get a Mac)

```sh
brew install xcodegen
xcodegen generate
open PathGame.xcodeproj
```
