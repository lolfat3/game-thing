import CoreGraphics

// MARK: - Small geometry helpers

extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat {
        let dx = other.x - x
        let dy = other.y - y
        return (dx * dx + dy * dy).squareRoot()
    }

    func lerp(to other: CGPoint, t: CGFloat) -> CGPoint {
        CGPoint(x: x + (other.x - x) * t, y: y + (other.y - y) * t)
    }
}

enum Geometry {
    /// True if the segment a→b touches `rect` (Liang–Barsky clipping).
    static func segment(_ a: CGPoint, _ b: CGPoint, intersects rect: CGRect) -> Bool {
        var tEnter: CGFloat = 0
        var tExit: CGFloat = 1
        let dx = b.x - a.x
        let dy = b.y - a.y
        let p: [CGFloat] = [-dx, dx, -dy, dy]
        let q: [CGFloat] = [a.x - rect.minX, rect.maxX - a.x, a.y - rect.minY, rect.maxY - a.y]

        for i in 0..<4 {
            if p[i] == 0 {
                if q[i] < 0 { return false }
            } else {
                let t = q[i] / p[i]
                if p[i] < 0 {
                    if t > tExit { return false }
                    if t > tEnter { tEnter = t }
                } else {
                    if t < tEnter { return false }
                    if t < tExit { tExit = t }
                }
            }
        }
        return true
    }
}

// MARK: - PathFollower

/// Moves a point along a polyline at whatever speed the caller feeds it.
/// Used for both enemies (loop / ping-pong) and the player (once).
struct PathFollower {
    enum Mode {
        case once      // travel to the end and stop
        case loop      // last point connects back to the first
        case pingPong  // travel to the end, then back again
    }

    let mode: Mode
    private(set) var points: [CGPoint]
    /// cumulative[i] = length along the polyline from points[0] to points[i]
    private var cumulative: [CGFloat]
    /// Total distance travelled (wrapped for looping modes).
    private(set) var distance: CGFloat = 0

    init(points raw: [CGPoint], mode: Mode, startOffset: CGFloat = 0) {
        var pts = raw
        if pts.isEmpty { pts = [.zero] }
        if mode == .loop, pts.count > 1, pts[0] != pts[pts.count - 1] {
            pts.append(pts[0])
        }

        var cum: [CGFloat] = [0]
        var running: CGFloat = 0
        for i in pts.indices.dropFirst() {
            running += pts[i - 1].distance(to: pts[i])
            cum.append(running)
        }

        self.mode = mode
        self.points = pts
        self.cumulative = cum
        advance(by: startOffset)
    }

    var totalLength: CGFloat { cumulative[cumulative.count - 1] }

    /// Only ever true for `.once` paths.
    var isFinished: Bool { mode == .once && distance >= totalLength }

    mutating func advance(by delta: CGFloat) {
        distance += max(0, delta)
        let total = totalLength
        switch mode {
        case .once:
            distance = min(distance, total)
        case .loop:
            distance = total > 0 ? distance.truncatingRemainder(dividingBy: total) : 0
        case .pingPong:
            distance = total > 0 ? distance.truncatingRemainder(dividingBy: total * 2) : 0
        }
    }

    /// Current position on the polyline.
    var position: CGPoint { locate().point }

    /// Current position followed by every vertex still ahead (handy for drawing what's left).
    var remainingPoints: [CGPoint] {
        let loc = locate()
        return [loc.point] + points[(loc.index + 1)...]
    }

    // MARK: Internals

    /// Distance measured from points[0] along the polyline, in 0...totalLength.
    private var distanceAlongPath: CGFloat {
        let total = totalLength
        switch mode {
        case .once, .loop:
            return min(distance, total)
        case .pingPong:
            return distance <= total ? distance : max(0, total * 2 - distance)
        }
    }

    private func locate() -> (index: Int, point: CGPoint) {
        guard points.count > 1 else { return (0, points[0]) }
        let d = distanceAlongPath

        // Binary search for the segment [lo, hi] containing d.
        var lo = 0
        var hi = points.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if cumulative[mid] <= d { lo = mid } else { hi = mid }
        }

        let segmentLength = cumulative[hi] - cumulative[lo]
        let t = segmentLength > 0 ? (d - cumulative[lo]) / segmentLength : 0
        return (lo, points[lo].lerp(to: points[hi], t: min(max(t, 0), 1)))
    }
}
