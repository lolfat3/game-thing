import SpriteKit
import UIKit

/// The whole game board: enemies on fixed paths, a player that follows
/// finger-drawn lines, and time that freezes while a finger is down.
final class GameScene: SKScene {

    /// Shared settings / progress. Read every frame, so admin-panel changes apply live.
    weak var state: GameState?

    // MARK: Tuning

    private enum Tuning {
        static let playerRadius: CGFloat = 11
        static let playerSpeed: CGFloat = 150
        static let exitRadius: CGFloat = 26
        /// A new line has to start within this distance of the player.
        static let grabRadius: CGFloat = 75
        /// Minimum spacing between sampled points of a drawn line.
        static let pointSpacing: CGFloat = 6
        /// < 1 makes enemy hits slightly forgiving.
        static let hitForgiveness: CGFloat = 0.92
        static let respawnDelay: TimeInterval = 0.7
    }

    private enum Palette {
        static let background = SKColor(red: 0.05, green: 0.06, blue: 0.11, alpha: 1)
        static let player = SKColor(red: 0.45, green: 0.90, blue: 1.00, alpha: 1)
        static let god = SKColor(red: 1.00, green: 0.82, blue: 0.25, alpha: 1)
        static let enemy = SKColor(red: 1.00, green: 0.30, blue: 0.33, alpha: 1)
        static let exit = SKColor(red: 0.35, green: 0.95, blue: 0.50, alpha: 1)
        static let wall = SKColor(red: 0.30, green: 0.33, blue: 0.45, alpha: 1)
        static let wallEdge = SKColor(red: 0.50, green: 0.54, blue: 0.70, alpha: 1)
        static let frozen = SKColor(red: 0.25, green: 0.55, blue: 1.00, alpha: 1)
    }

    private enum Layer {
        static let grid: CGFloat = 0
        static let level: CGFloat = 1
        static let enemyPaths: CGFloat = 2
        static let committedPath: CGFloat = 3
        static let enemies: CGFloat = 10
        static let tint: CGFloat = 20
        static let draftPath: CGFloat = 25
        static let player: CGFloat = 30
        static let hud: CGFloat = 40
        static let flash: CGFloat = 50
    }

    private static let respawnKey = "respawn"
    private static let fontName = "AvenirNext-Bold"

    // MARK: State

    private enum Phase { case playing, dead, won }

    private final class Enemy {
        let spec: EnemySpec
        var follower: PathFollower
        let node: SKShapeNode

        init(spec: EnemySpec, follower: PathFollower, node: SKShapeNode) {
            self.spec = spec
            self.follower = follower
            self.node = node
        }
    }

    private var level: Level = Level.all[0]
    private var phase: Phase = .playing
    private var lastUpdateTime: TimeInterval = 0

    private var playerPosition: CGPoint = .zero
    private var playerPath: PathFollower?
    private var enemies: [Enemy] = []

    // Drawing
    private var activeTouch: UITouch?
    private var isFrozen = false
    /// True once the current touch has "grabbed" the player and is laying down a line.
    private var isDrawing = false
    private var draft: [CGPoint] = []
    /// Finger position when the latest sample was rejected by a wall (for the red feedback line).
    private var blockedFinger: CGPoint?

    private var freezeAmount: CGFloat = 0
    private var showingGodColor = false

    // MARK: Nodes

    private let levelLayer = SKNode()
    private let enemyPathLayer = SKNode()
    private let enemyLayer = SKNode()
    private let committedPathNode = SKShapeNode()
    private let draftPathNode = SKShapeNode()
    private let blockedLineNode = SKShapeNode()
    private let playerNode = SKShapeNode(circleOfRadius: Tuning.playerRadius)
    private let grabRing = SKShapeNode(circleOfRadius: Tuning.grabRadius)
    private let tintNode = SKSpriteNode(color: Palette.frozen, size: Level.boardSize)
    private let frozenBorder = SKShapeNode()
    private let frozenLabel = SKLabelNode(fontNamed: GameScene.fontName)
    private let hintLabel = SKLabelNode(fontNamed: "AvenirNext-Medium")
    private let flashNode = SKSpriteNode(color: Palette.enemy, size: Level.boardSize)

    // MARK: Setup

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .aspectFit
        backgroundColor = Palette.background
        buildStaticNodes()
        load(Level.all[0])
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private func buildStaticNodes() {
        let board = CGRect(origin: .zero, size: size)
        let center = CGPoint(x: board.midX, y: board.midY)

        // Faint grid so the board doesn't look empty.
        let gridPath = CGMutablePath()
        var x: CGFloat = 40
        while x < board.width {
            gridPath.move(to: CGPoint(x: x, y: 0))
            gridPath.addLine(to: CGPoint(x: x, y: board.height))
            x += 40
        }
        var y: CGFloat = 40
        while y < board.height {
            gridPath.move(to: CGPoint(x: 0, y: y))
            gridPath.addLine(to: CGPoint(x: board.width, y: y))
            y += 40
        }
        let grid = SKShapeNode(path: gridPath)
        grid.strokeColor = SKColor(white: 1, alpha: 0.045)
        grid.lineWidth = 1
        grid.zPosition = Layer.grid
        addChild(grid)

        let border = SKShapeNode(rect: board.insetBy(dx: 1, dy: 1))
        border.strokeColor = SKColor(white: 1, alpha: 0.18)
        border.fillColor = .clear
        border.lineWidth = 2
        border.zPosition = Layer.grid
        addChild(border)

        levelLayer.zPosition = Layer.level
        addChild(levelLayer)

        enemyPathLayer.zPosition = Layer.enemyPaths
        addChild(enemyPathLayer)

        committedPathNode.strokeColor = Palette.player.withAlphaComponent(0.75)
        committedPathNode.fillColor = .clear
        committedPathNode.lineWidth = 4
        committedPathNode.lineCap = .round
        committedPathNode.lineJoin = .round
        committedPathNode.zPosition = Layer.committedPath
        addChild(committedPathNode)

        enemyLayer.zPosition = Layer.enemies
        addChild(enemyLayer)

        // Frozen-time visuals: blue tint + bright border + label.
        tintNode.position = center
        tintNode.alpha = 0
        tintNode.zPosition = Layer.tint
        addChild(tintNode)

        frozenBorder.path = CGPath(rect: board.insetBy(dx: 4, dy: 4), transform: nil)
        frozenBorder.strokeColor = Palette.frozen
        frozenBorder.fillColor = .clear
        frozenBorder.lineWidth = 8
        frozenBorder.alpha = 0
        frozenBorder.zPosition = Layer.tint
        addChild(frozenBorder)

        frozenLabel.text = "TIME FROZEN"
        frozenLabel.fontSize = 20
        frozenLabel.fontColor = .white
        frozenLabel.verticalAlignmentMode = .center
        frozenLabel.position = CGPoint(x: board.midX, y: board.height - 30)
        frozenLabel.alpha = 0
        frozenLabel.zPosition = Layer.hud
        addChild(frozenLabel)

        draftPathNode.strokeColor = .white
        draftPathNode.fillColor = .clear
        draftPathNode.lineWidth = 5
        draftPathNode.lineCap = .round
        draftPathNode.lineJoin = .round
        draftPathNode.zPosition = Layer.draftPath
        addChild(draftPathNode)

        blockedLineNode.strokeColor = Palette.enemy.withAlphaComponent(0.8)
        blockedLineNode.fillColor = .clear
        blockedLineNode.lineWidth = 2
        blockedLineNode.zPosition = Layer.draftPath
        addChild(blockedLineNode)

        grabRing.strokeColor = .white
        grabRing.fillColor = SKColor(white: 1, alpha: 0.06)
        grabRing.lineWidth = 1.5
        grabRing.alpha = 0
        grabRing.zPosition = Layer.draftPath
        addChild(grabRing)

        playerNode.fillColor = Palette.player
        playerNode.strokeColor = .white
        playerNode.lineWidth = 2
        playerNode.zPosition = Layer.player
        addChild(playerNode)

        hintLabel.fontSize = 14
        hintLabel.fontColor = SKColor(white: 1, alpha: 0.6)
        hintLabel.numberOfLines = 0
        hintLabel.preferredMaxLayoutWidth = board.width - 50
        hintLabel.horizontalAlignmentMode = .center
        hintLabel.verticalAlignmentMode = .bottom
        hintLabel.position = CGPoint(x: board.midX, y: 14)
        hintLabel.zPosition = Layer.hud
        addChild(hintLabel)

        flashNode.position = center
        flashNode.alpha = 0
        flashNode.zPosition = Layer.flash
        addChild(flashNode)
    }

    // MARK: Level loading

    /// Builds everything level-specific and puts the player on the start point.
    func load(_ newLevel: Level) {
        level = newLevel
        levelLayer.removeAllChildren()
        enemyPathLayer.removeAllChildren()
        enemyLayer.removeAllChildren()
        enemies.removeAll()

        for wall in level.walls {
            let node = SKShapeNode(rect: wall, cornerRadius: 3)
            node.fillColor = Palette.wall
            node.strokeColor = Palette.wallEdge
            node.lineWidth = 1.5
            levelLayer.addChild(node)
        }

        let startMarker = SKShapeNode(circleOfRadius: Tuning.playerRadius + 7)
        startMarker.position = level.start
        startMarker.strokeColor = SKColor(white: 1, alpha: 0.22)
        startMarker.fillColor = .clear
        startMarker.lineWidth = 1.5
        levelLayer.addChild(startMarker)

        let exitNode = SKShapeNode(circleOfRadius: Tuning.exitRadius)
        exitNode.position = level.exit
        exitNode.fillColor = Palette.exit.withAlphaComponent(0.22)
        exitNode.strokeColor = Palette.exit
        exitNode.lineWidth = 3
        exitNode.run(.repeatForever(.sequence([
            .scale(to: 1.12, duration: 0.7),
            .scale(to: 1.0, duration: 0.7),
        ])))
        levelLayer.addChild(exitNode)

        let exitLabel = SKLabelNode(fontNamed: GameScene.fontName)
        exitLabel.text = "EXIT"
        exitLabel.fontSize = 12
        exitLabel.fontColor = Palette.exit
        exitLabel.verticalAlignmentMode = .center
        exitLabel.position = level.exit
        levelLayer.addChild(exitLabel)

        for spec in level.enemies {
            let follower = PathFollower(points: spec.path, mode: spec.mode)

            // Faint dashed line showing where this enemy walks.
            let line = CGMutablePath()
            line.addLines(between: follower.points)
            let pathNode = SKShapeNode(path: line.copy(dashingWithPhase: 0, lengths: [5, 7]))
            pathNode.strokeColor = Palette.enemy.withAlphaComponent(0.38)
            pathNode.fillColor = .clear
            pathNode.lineWidth = 2
            enemyPathLayer.addChild(pathNode)

            let node = SKShapeNode(circleOfRadius: spec.radius)
            node.fillColor = Palette.enemy
            node.strokeColor = SKColor(red: 0.45, green: 0.05, blue: 0.10, alpha: 1)
            node.lineWidth = 3
            enemyLayer.addChild(node)

            enemies.append(Enemy(spec: spec, follower: follower, node: node))
        }

        hintLabel.text = level.hint ?? ""
        resetRun()
    }

    /// Restart the current level from scratch.
    func restart() {
        resetRun()
    }

    private func resetRun() {
        removeAction(forKey: GameScene.respawnKey)
        phase = .playing

        activeTouch = nil
        isFrozen = false
        isDrawing = false
        draft.removeAll()
        blockedFinger = nil

        playerPath = nil
        playerPosition = level.start
        playerNode.removeAllActions()
        playerNode.position = playerPosition
        playerNode.setScale(1)
        playerNode.alpha = 1

        for enemy in enemies {
            var follower = PathFollower(points: enemy.spec.path, mode: enemy.spec.mode)
            follower.advance(by: enemy.spec.phase * follower.totalLength)
            enemy.follower = follower
            enemy.node.position = follower.position
        }

        refreshPathNodes()
    }

    // MARK: Touch → drawing

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard phase == .playing, activeTouch == nil, state?.isPaused != true,
              let touch = touches.first else { return }

        activeTouch = touch
        isFrozen = true
        isDrawing = false
        blockedFinger = nil
        draft = [playerPosition]
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        extendDraft(toward: touch.location(in: self))
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(touch) else { return }
        extendDraft(toward: touch.location(in: self))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(touch) else { return }
        finishTouch(commit: true)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(touch) else { return }
        finishTouch(commit: false)
    }

    private func extendDraft(toward rawPoint: CGPoint) {
        let point = clampToBoard(rawPoint)

        // The line has to start near the player; sliding into the ring also grabs it.
        if !isDrawing {
            guard point.distance(to: playerPosition) <= Tuning.grabRadius else {
                refreshPathNodes()
                return
            }
            isDrawing = true
        }

        if let last = draft.last, last.distance(to: point) >= Tuning.pointSpacing {
            if isBlocked(from: last, to: point) {
                blockedFinger = point
            } else {
                blockedFinger = nil
                draft.append(point)
            }
        }
        refreshPathNodes()
    }

    private func finishTouch(commit: Bool) {
        if commit, isDrawing, draft.count >= 2 {
            playerPath = PathFollower(points: draft, mode: .once)
        }
        activeTouch = nil
        isFrozen = false
        isDrawing = false
        draft.removeAll()
        blockedFinger = nil
        refreshPathNodes()
    }

    private func clampToBoard(_ point: CGPoint) -> CGPoint {
        let r = Tuning.playerRadius
        return CGPoint(x: min(max(point.x, r), size.width - r),
                       y: min(max(point.y, r), size.height - r))
    }

    /// Would the player's body clip a wall while walking a→b?
    private func isBlocked(from a: CGPoint, to b: CGPoint) -> Bool {
        let r = Tuning.playerRadius
        for wall in level.walls where Geometry.segment(a, b, intersects: wall.insetBy(dx: -r, dy: -r)) {
            return true
        }
        return false
    }

    // MARK: Game loop

    override func update(_ currentTime: TimeInterval) {
        // Clamp the step so returning from the menu / background never teleports anything.
        let realDelta = lastUpdateTime == 0 ? 0 : min(max(currentTime - lastUpdateTime, 0), 1.0 / 30.0)
        lastUpdateTime = currentTime

        updateOverlays(realDelta: CGFloat(realDelta))

        guard let state = state, phase == .playing, !isFrozen, !state.isPaused else { return }

        // Slow-mo scales everything; the enemy speed slider only scales enemies.
        let delta = CGFloat(realDelta) * CGFloat(state.timeScale)
        let enemyScale = CGFloat(state.enemySpeedScale)

        for enemy in enemies {
            enemy.follower.advance(by: enemy.spec.speed * enemyScale * delta)
            enemy.node.position = enemy.follower.position
        }

        if var path = playerPath {
            path.advance(by: Tuning.playerSpeed * delta)
            playerPosition = path.position
            playerPath = path.isFinished ? nil : path
            playerNode.position = playerPosition
            refreshPathNodes()
        }

        if playerPosition.distance(to: level.exit) < Tuning.exitRadius {
            win()
            return
        }

        if !state.godMode {
            for enemy in enemies {
                let hitDistance = (enemy.spec.radius + Tuning.playerRadius) * Tuning.hitForgiveness
                if enemy.follower.position.distance(to: playerPosition) < hitDistance {
                    die()
                    return
                }
            }
        }
    }

    /// Things that keep animating even while time is frozen.
    private func updateOverlays(realDelta: CGFloat) {
        let target: CGFloat = isFrozen ? 1 : 0
        freezeAmount += (target - freezeAmount) * min(1, realDelta * 14)

        tintNode.alpha = 0.24 * freezeAmount
        frozenBorder.alpha = 0.9 * freezeAmount
        frozenLabel.alpha = freezeAmount
        grabRing.position = playerPosition
        grabRing.alpha = freezeAmount * (isDrawing ? 0.2 : 0.9)

        enemyPathLayer.isHidden = !(state?.showEnemyPaths ?? true)

        let god = state?.godMode ?? false
        if god != showingGodColor {
            showingGodColor = god
            playerNode.fillColor = god ? Palette.god : Palette.player
        }
    }

    private func refreshPathNodes() {
        committedPathNode.path = playerPath.flatMap { polyline($0.remainingPoints) }
        committedPathNode.alpha = isDrawing ? 0.3 : 1

        draftPathNode.path = polyline(draft)

        if let finger = blockedFinger, let last = draft.last {
            blockedLineNode.path = polyline([last, finger])?.copy(dashingWithPhase: 0, lengths: [4, 6])
        } else {
            blockedLineNode.path = nil
        }
    }

    private func polyline(_ points: [CGPoint]) -> CGPath? {
        guard points.count >= 2 else { return nil }
        let path = CGMutablePath()
        path.addLines(between: points)
        return path
    }

    // MARK: Win / lose

    private func die() {
        phase = .dead
        playerPath = nil
        refreshPathNodes()

        flashNode.removeAllActions()
        flashNode.alpha = 0.45
        flashNode.run(.fadeOut(withDuration: 0.5))
        playerNode.run(.group([
            .scale(to: 2.4, duration: 0.35),
            .fadeOut(withDuration: 0.35),
        ]))
        UINotificationFeedbackGenerator().notificationOccurred(.error)

        run(.sequence([
            .wait(forDuration: Tuning.respawnDelay),
            .run { [weak self] in self?.resetRun() },
        ]), withKey: GameScene.respawnKey)

        DispatchQueue.main.async { [weak self] in
            self?.state?.registerDeath()
        }
    }

    private func win() {
        phase = .won
        playerPath = nil
        refreshPathNodes()

        playerNode.run(.group([
            .move(to: level.exit, duration: 0.25),
            .scale(to: 0.2, duration: 0.25),
        ]))
        UINotificationFeedbackGenerator().notificationOccurred(.success)

        DispatchQueue.main.async { [weak self] in
            self?.state?.levelCompleted()
        }
    }
}
