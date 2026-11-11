import CoreGraphics

// MARK: - Level data model
//
// Every level lives on a fixed 400 x 800 board (portrait). Origin is the
// bottom-left corner, +y is up (SpriteKit convention). The scene is scaled to
// fit whatever device it runs on, so levels never need device-specific numbers.

struct EnemySpec {
    /// Polyline the enemy walks along.
    let path: [CGPoint]
    /// `.loop` joins the last point back to the first, `.pingPong` reverses at the ends.
    let mode: PathFollower.Mode
    /// Board units per second.
    let speed: CGFloat
    /// Where along the path the enemy starts, as a 0...1 fraction of its length.
    var phase: CGFloat = 0
    var radius: CGFloat = 14
}

struct Level {
    let name: String
    let start: CGPoint
    let exit: CGPoint
    let enemies: [EnemySpec]
    var walls: [CGRect] = []
    var hint: String? = nil

    static let boardSize = CGSize(width: 400, height: 800)
}

// MARK: - Tiny builders to keep the level table readable

private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

private func wall(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
    CGRect(x: x, y: y, width: w, height: h)
}

/// Regular polygon approximating a circle, for orbiting enemies.
private func ring(center: CGPoint, radius: CGFloat, segments: Int = 20) -> [CGPoint] {
    (0..<segments).map { i in
        let angle = CGFloat(i) / CGFloat(segments) * 2 * .pi
        return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
    }
}

// MARK: - The 10 levels

extension Level {
    static let all: [Level] = [

        // 1 — one slow patrol, just learn the controls
        Level(
            name: "First Steps",
            start: p(200, 90),
            exit: p(200, 710),
            enemies: [
                EnemySpec(path: [p(60, 400), p(340, 400)], mode: .pingPong, speed: 110),
            ],
            hint: "Hold near the dot to freeze time and draw a path.\nLet go to move."
        ),

        // 2 — two patrols, teaches redrawing mid-run
        Level(
            name: "Two Lanes",
            start: p(200, 90),
            exit: p(200, 710),
            enemies: [
                EnemySpec(path: [p(50, 300), p(350, 300)], mode: .pingPong, speed: 150),
                EnemySpec(path: [p(350, 520), p(50, 520)], mode: .pingPong, speed: 170),
            ],
            hint: "Touch again mid-run to freeze time and redraw."
        ),

        // 3 — exit sits inside a looping patrol
        Level(
            name: "Ring Road",
            start: p(200, 90),
            exit: p(200, 410),
            enemies: [
                EnemySpec(path: [p(90, 260), p(310, 260), p(310, 560), p(90, 560)],
                          mode: .loop, speed: 180),
                EnemySpec(path: [p(90, 260), p(310, 260), p(310, 560), p(90, 560)],
                          mode: .loop, speed: 180, phase: 0.5),
            ]
        ),

        // 4 — first walls: one doorway with a guard walking through it
        Level(
            name: "Doorway",
            start: p(200, 90),
            exit: p(200, 725),
            enemies: [
                EnemySpec(path: [p(200, 250), p(200, 550)], mode: .pingPong, speed: 130),
                EnemySpec(path: [p(50, 630), p(350, 630)], mode: .pingPong, speed: 160),
            ],
            walls: [
                wall(0, 385, 150, 30),
                wall(250, 385, 150, 30),
            ],
            hint: "Walls block your line. Find the gap."
        ),

        // 5 — S-shaped corridor, a guard in each bend
        Level(
            name: "Switchback",
            start: p(60, 90),
            exit: p(330, 720),
            enemies: [
                EnemySpec(path: [p(40, 385), p(360, 385)], mode: .pingPong, speed: 170),
                EnemySpec(path: [p(340, 180), p(340, 350)], mode: .pingPong, speed: 100),
                EnemySpec(path: [p(60, 420), p(60, 620)], mode: .pingPong, speed: 110),
            ],
            walls: [
                wall(0, 270, 280, 24),
                wall(120, 500, 280, 24),
            ]
        ),

        // 6 — three enemies orbiting the exit
        Level(
            name: "Orbit",
            start: p(200, 80),
            exit: p(200, 430),
            enemies: [
                EnemySpec(path: ring(center: p(200, 430), radius: 125), mode: .loop, speed: 200),
                EnemySpec(path: ring(center: p(200, 430), radius: 125), mode: .loop, speed: 200, phase: 1.0 / 3.0),
                EnemySpec(path: ring(center: p(200, 430), radius: 125), mode: .loop, speed: 200, phase: 2.0 / 3.0),
            ]
        ),

        // 7 — two fast zig-zaggers crossing each other, plus a goalkeeper
        Level(
            name: "Pinball",
            start: p(200, 80),
            exit: p(200, 740),
            enemies: [
                EnemySpec(path: [p(50, 220), p(350, 340), p(50, 460), p(350, 580)],
                          mode: .pingPong, speed: 220),
                EnemySpec(path: [p(350, 220), p(50, 340), p(350, 460), p(50, 580)],
                          mode: .pingPong, speed: 220, phase: 0.25),
                EnemySpec(path: [p(50, 665), p(350, 665)], mode: .pingPong, speed: 160),
            ]
        ),

        // 8 — exit is boxed in; the only way in is over the top
        Level(
            name: "Vault",
            start: p(200, 90),
            exit: p(200, 390),
            enemies: [
                EnemySpec(path: [p(65, 265), p(335, 265), p(335, 585), p(65, 585)],
                          mode: .loop, speed: 190),
                EnemySpec(path: [p(140, 470), p(260, 470)], mode: .pingPong, speed: 120),
                EnemySpec(path: [p(40, 690), p(360, 690)], mode: .pingPong, speed: 160),
            ],
            walls: [
                wall(90, 300, 24, 240),
                wall(286, 300, 24, 240),
                wall(90, 300, 220, 24),
            ]
        ),

        // 9 — three walls, three fast sweepers
        Level(
            name: "Gauntlet",
            start: p(80, 90),
            exit: p(80, 725),
            enemies: [
                EnemySpec(path: [p(30, 305), p(370, 305)], mode: .pingPong, speed: 230),
                EnemySpec(path: [p(370, 475), p(30, 475)], mode: .pingPong, speed: 250),
                EnemySpec(path: [p(40, 650), p(360, 650)], mode: .pingPong, speed: 200),
            ],
            walls: [
                wall(0, 220, 260, 20),
                wall(140, 390, 260, 20),
                wall(0, 560, 260, 20),
            ]
        ),

        // 10 — everything at once, all squeezed through one gap
        Level(
            name: "Finale",
            start: p(200, 70),
            exit: p(200, 735),
            enemies: [
                EnemySpec(path: [p(40, 160), p(360, 640)], mode: .pingPong, speed: 260),
                EnemySpec(path: [p(360, 160), p(40, 640)], mode: .pingPong, speed: 260, phase: 0.5),
                EnemySpec(path: [p(150, 290), p(250, 290), p(250, 510), p(150, 510)],
                          mode: .loop, speed: 230),
            ],
            walls: [
                wall(0, 390, 130, 20),
                wall(270, 390, 130, 20),
            ]
        ),
    ]
}
