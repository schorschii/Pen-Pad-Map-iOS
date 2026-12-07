//
//  DemoMap.swift
//  Pen&Pad Map
//

import UIKit

/// A small fantasy map drawn in code: ocean with a sandy coast, mountains,
/// a river flowing to the sea, a forest and a castle.
/// Random details (waves, grass, trees) use a fixed seed, so the map always looks the same.
enum DemoMap {

    static let size = CGSize(width: 360, height: 480)
    private static let renderScale: CGFloat = 3

    static func render() -> UIImage {
        UIGraphicsBeginImageContextWithOptions(size, true, renderScale)
        defer { UIGraphicsEndImageContext() }
        guard let ctx = UIGraphicsGetCurrentContext() else { return UIImage() }
        var random = SeededRandom(seed: 42)
        let rect = CGRect(origin: .zero, size: size)

        // Ocean with a few wave marks.
        rgb(0.16, 0.42, 0.62).setFill()
        UIRectFill(rect)
        rgb(1, 1, 1, 0.35).setStroke()
        for _ in 0..<45 {
            let x = random.next() * size.width, y = random.next() * size.height
            let wave = UIBezierPath()
            wave.move(to: CGPoint(x: x, y: y))
            wave.addQuadCurve(to: CGPoint(x: x + 10, y: y), controlPoint: CGPoint(x: x + 5, y: y - 4))
            wave.lineWidth = 1.2
            wave.stroke()
        }

        // Land (top and right), with shallow water around the coast.
        let land = smoothPath(through: [
            (-10, -10), (370, -10), (370, 490), (250, 490), (235, 452), (200, 430), (168, 442),
            (128, 416), (90, 400), (68, 360), (40, 330), (30, 290), (46, 250), (26, 210),
            (32, 170), (16, 130), (-10, 110),
        ].map { CGPoint(x: $0.0, y: $0.1) })
        rgb(0.33, 0.60, 0.74).setStroke()
        land.lineWidth = 40
        land.stroke()
        rgb(0.50, 0.76, 0.84).setStroke()
        land.lineWidth = 20
        land.stroke()
        rgb(0.55, 0.72, 0.38).setFill()
        land.fill()

        ctx.saveGState()
        land.addClip()

        // Grass tufts.
        rgb(0.42, 0.60, 0.28, 0.6).setStroke()
        for _ in 0..<450 {
            let x = random.next() * size.width, y = random.next() * size.height
            let tuft = UIBezierPath()
            tuft.move(to: CGPoint(x: x - 2, y: y - 2.5))
            tuft.addLine(to: CGPoint(x: x, y: y))
            tuft.addLine(to: CGPoint(x: x + 2, y: y - 3))
            tuft.lineWidth = 0.8
            tuft.stroke()
        }

        // Sandy beach: the inner half of a wide stroke along the coast.
        rgb(0.93, 0.85, 0.62).setStroke()
        land.lineWidth = 30
        land.stroke()

        drawRiver()
        drawForest(random: &random)
        drawMountains()
        drawCastle(at: CGPoint(x: 292, y: 292))
        ctx.restoreGState()

        // Coastline and frame.
        rgb(0.55, 0.45, 0.28, 0.6).setStroke()
        land.lineWidth = 1
        land.stroke()
        let frame = UIBezierPath(rect: rect.insetBy(dx: 1.5, dy: 1.5))
        rgb(0.30, 0.22, 0.14).setStroke()
        frame.lineWidth = 3
        frame.stroke()

        return UIGraphicsGetImageFromCurrentImageContext() ?? UIImage()
    }

    // MARK: - Features

    /// Springs from the foot of the mountains and flows south-west into the sea.
    private static func drawRiver() {
        let river = smoothPath(through: [
            (244, 108), (238, 160), (252, 214), (222, 268), (196, 322), (172, 378), (150, 446),
        ].map { CGPoint(x: $0.0, y: $0.1) }, closed: false)
        river.lineCapStyle = .round
        river.lineJoinStyle = .round
        rgb(0.20, 0.45, 0.68).setStroke()
        river.lineWidth = 7
        river.stroke()
        rgb(0.42, 0.67, 0.86).setStroke()
        river.lineWidth = 3
        river.stroke()
    }

    /// Round tree tops scattered inside an ellipse, drawn back to front.
    private static func drawForest(random: inout SeededRandom) {
        let center = CGPoint(x: 108, y: 215), radiusX: CGFloat = 56, radiusY: CGFloat = 72
        var trees: [(point: CGPoint, radius: CGFloat)] = []
        while trees.count < 70 {
            let dx = (random.next() * 2 - 1), dy = (random.next() * 2 - 1)
            guard dx * dx + dy * dy <= 1 else { continue }
            trees.append((CGPoint(x: center.x + dx * radiusX, y: center.y + dy * radiusY), 7 + random.next() * 4))
        }
        for tree in trees.sorted(by: { $0.point.y < $1.point.y }) {
            let p = tree.point, r = tree.radius
            rgb(0, 0, 0, 0.25).setFill()
            circle(CGPoint(x: p.x + 2, y: p.y + 2.5), r).fill()
            rgb(0.17, 0.40, 0.19).setFill()
            circle(p, r).fill()
            rgb(0.29, 0.54, 0.27).setFill()
            circle(CGPoint(x: p.x - r * 0.25, y: p.y - r * 0.25), r * 0.55).fill()
        }
    }

    /// Peaks with a lit and a shaded side and snow caps, drawn back to front.
    private static func drawMountains() {
        let mountains: [(x: CGFloat, base: CGFloat, width: CGFloat, height: CGFloat)] = [
            (265, 70, 64, 52), (322, 78, 70, 58), (214, 94, 60, 46),
            (290, 110, 84, 72), (346, 114, 56, 44), (238, 120, 58, 40),
        ]
        for m in mountains {
            let peak = CGPoint(x: m.x, y: m.base - m.height)
            let left = CGPoint(x: m.x - m.width / 2, y: m.base)
            let right = CGPoint(x: m.x + m.width / 2, y: m.base)
            let ridgeFoot = CGPoint(x: m.x + m.width * 0.08, y: m.base)

            rgb(0.64, 0.60, 0.53).setFill()
            polygon([peak, left, ridgeFoot]).fill()
            rgb(0.45, 0.41, 0.37).setFill()
            polygon([peak, ridgeFoot, right]).fill()

            // Snow cap with a jagged lower edge.
            let f: CGFloat = 0.32
            let snowLeft = CGPoint(x: peak.x + (left.x - peak.x) * f, y: peak.y + (left.y - peak.y) * f)
            let snowRight = CGPoint(x: peak.x + (right.x - peak.x) * f, y: peak.y + (right.y - peak.y) * f)
            rgb(0.97, 0.97, 0.99).setFill()
            polygon([
                peak, snowRight,
                CGPoint(x: m.x + m.width * 0.07, y: snowLeft.y - m.height * 0.05),
                CGPoint(x: m.x - m.width * 0.02, y: snowLeft.y + m.height * 0.06),
                CGPoint(x: m.x - m.width * 0.09, y: snowLeft.y - m.height * 0.03),
                snowLeft,
            ]).fill()

            let outline = polygon([peak, left, right])
            outline.lineJoinStyle = .round
            outline.lineWidth = 1
            rgb(0.30, 0.27, 0.24).setStroke()
            outline.stroke()
        }
    }

    /// A small stone castle: keep, curtain wall, two towers with red roofs, gate and flag.
    /// `base` is the bottom centre of the wall.
    private static func drawCastle(at base: CGPoint) {
        let x = base.x, y = base.y
        let stone = rgb(0.74, 0.72, 0.68), stoneLight = rgb(0.82, 0.80, 0.76)
        let line = rgb(0.33, 0.31, 0.28), roof = rgb(0.70, 0.20, 0.18), dark = rgb(0.22, 0.18, 0.14)

        func block(_ r: CGRect, _ fill: UIColor) {
            fill.setFill()
            UIRectFill(r)
            line.setStroke()
            let path = UIBezierPath(rect: r)
            path.lineWidth = 1
            path.stroke()
        }
        func battlements(fromX: CGFloat, toX: CGFloat, topY: CGFloat, _ fill: UIColor) {
            var cx = fromX
            while cx + 4 <= toX + 0.5 {
                block(CGRect(x: cx, y: topY - 4, width: 4, height: 4), fill)
                cx += 8
            }
        }

        rgb(0, 0, 0, 0.22).setFill()
        UIBezierPath(ovalIn: CGRect(x: x - 44, y: y - 6, width: 88, height: 13)).fill()

        // Keep with windows and flag.
        battlements(fromX: x - 11, toX: x + 11, topY: y - 50, stoneLight)
        block(CGRect(x: x - 11, y: y - 50, width: 22, height: 30), stoneLight)
        dark.setFill()
        UIRectFill(CGRect(x: x - 6, y: y - 43, width: 3, height: 5))
        UIRectFill(CGRect(x: x + 3, y: y - 43, width: 3, height: 5))
        let pole = UIBezierPath()
        pole.move(to: CGPoint(x: x, y: y - 54))
        pole.addLine(to: CGPoint(x: x, y: y - 70))
        pole.lineWidth = 1
        line.setStroke()
        pole.stroke()
        roof.setFill()
        polygon([CGPoint(x: x, y: y - 70), CGPoint(x: x + 11, y: y - 66.5), CGPoint(x: x, y: y - 63)]).fill()

        // Curtain wall.
        battlements(fromX: x - 26, toX: x + 26, topY: y - 26, stone)
        block(CGRect(x: x - 28, y: y - 26, width: 56, height: 26), stone)

        // Corner towers with conical roofs.
        for towerX in [x - 36, x + 24] {
            block(CGRect(x: towerX, y: y - 38, width: 12, height: 39), stoneLight)
            roof.setFill()
            let cone = polygon([CGPoint(x: towerX - 3, y: y - 38), CGPoint(x: towerX + 15, y: y - 38),
                                CGPoint(x: towerX + 6, y: y - 56)])
            cone.fill()
            line.setStroke()
            cone.lineWidth = 1
            cone.stroke()
            dark.setFill()
            UIRectFill(CGRect(x: towerX + 4.5, y: y - 30, width: 3, height: 5))
        }

        // Arched gate.
        let gate = UIBezierPath()
        gate.move(to: CGPoint(x: x - 6, y: y))
        gate.addLine(to: CGPoint(x: x - 6, y: y - 10))
        gate.addArc(withCenter: CGPoint(x: x, y: y - 10), radius: 6, startAngle: .pi, endAngle: 0, clockwise: true)
        gate.addLine(to: CGPoint(x: x + 6, y: y))
        gate.close()
        dark.setFill()
        gate.fill()
    }

    // MARK: - Helpers

    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor {
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }

    private static func circle(_ center: CGPoint, _ radius: CGFloat) -> UIBezierPath {
        return UIBezierPath(ovalIn: CGRect(x: center.x - radius, y: center.y - radius,
                                           width: radius * 2, height: radius * 2))
    }

    private static func polygon(_ points: [CGPoint]) -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to: points[0])
        points.dropFirst().forEach { path.addLine(to: $0) }
        path.close()
        return path
    }

    /// Smooth curve through all points (Catmull-Rom spline converted to Bézier segments).
    private static func smoothPath(through points: [CGPoint], closed: Bool = true) -> UIBezierPath {
        let path = UIBezierPath()
        let n = points.count
        func point(_ i: Int) -> CGPoint {
            return closed ? points[(i + n) % n] : points[min(max(i, 0), n - 1)]
        }
        path.move(to: points[0])
        for i in 0..<(closed ? n : n - 1) {
            let p0 = point(i - 1), p1 = point(i), p2 = point(i + 1), p3 = point(i + 2)
            path.addCurve(
                to: p2,
                controlPoint1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                controlPoint2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
        }
        if closed { path.close() }
        return path
    }
}

/// Small deterministic random generator (LCG), so generated details are identical on every run.
private struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    /// A value in 0..<1.
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(state >> 33) / CGFloat(1 << 31)
    }
}
