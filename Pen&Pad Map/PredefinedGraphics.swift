//
//  PredefinedGraphics.swift
//  Pen&Pad Map
//

import UIKit

/// A built-in graphic that can be placed on the map as a layer.
/// Tokens and pins are drawn in code at a high scale, so they stay sharp when pinched larger;
/// maps are SVG assets that are rasterized when placed.
struct PredefinedGraphic {
    let name: String
    /// Natural size in points; tokens and pins are placed at this size.
    let size: CGSize
    /// For maps the vector image from the asset catalog, otherwise a high-resolution bitmap.
    let image: UIImage
    /// Maps are scaled up to fill the map view when placed.
    var fillsScreen = false
    /// False for maps with a transparent background, so the transparency is kept when rasterizing.
    var isOpaque = true

    /// The image to place at `displaySize`. Maps are rasterized from their vector data,
    /// so they are sharp at the size they are shown; other graphics are returned unchanged.
    func image(displayedAt displaySize: CGSize) -> UIImage {
        guard fillsScreen else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = UIScreen.main.scale
        format.opaque = isOpaque
        return UIGraphicsImageRenderer(size: displaySize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: displaySize))
        }
    }
}

struct PredefinedGraphicCategory {
    let title: String
    let graphics: [PredefinedGraphic]
}

enum PredefinedGraphics {

    /// Token colours. `symbol` is the colour of the figure / pin dot, chosen for contrast.
    private static let colors: [(name: String, color: UIColor, symbol: UIColor)] = {
        let light = UIColor.white
        let dark = UIColor(white: 0.25, alpha: 1)
        return [
            (NSLocalizedString("Red", comment: ""), UIColor(red: 0.86, green: 0.20, blue: 0.18, alpha: 1), light),
            (NSLocalizedString("Green", comment: ""), UIColor(red: 0.20, green: 0.65, blue: 0.30, alpha: 1), light),
            (NSLocalizedString("Blue", comment: ""), UIColor(red: 0.16, green: 0.45, blue: 0.85, alpha: 1), light),
            (NSLocalizedString("Yellow", comment: ""), UIColor(red: 0.98, green: 0.82, blue: 0.15, alpha: 1), dark),
            (NSLocalizedString("Pink", comment: ""), UIColor(red: 0.93, green: 0.40, blue: 0.67, alpha: 1), light),
            (NSLocalizedString("Black", comment: ""), UIColor(white: 0.13, alpha: 1), light),
            (NSLocalizedString("White", comment: ""), UIColor(white: 0.98, alpha: 1), dark),
            (NSLocalizedString("Gray", comment: ""), UIColor(white: 0.55, alpha: 1), light),
        ]
    }()

    /// Pixels per point the graphics are rendered at (a 60 pt token is 360 px wide).
    private static let renderScale: CGFloat = 6

    static let categories: [PredefinedGraphicCategory] = [
        PredefinedGraphicCategory(
            title: NSLocalizedString("Maps", comment: ""),
            graphics: [
                map(name: NSLocalizedString("Landscape", comment: ""), asset: "map_island"),
                map(name: NSLocalizedString("Dungeon", comment: ""), asset: "map_dungeon"),
                map(name: NSLocalizedString("Ludo Board", comment: ""), asset: "map_ludo", isOpaque: false),
                map(name: NSLocalizedString("Chess Board", comment: ""), asset: "map_chess"),
                map(name: NSLocalizedString("Go Board", comment: ""), asset: "map_go"),
            ].compactMap { $0 }),
        PredefinedGraphicCategory(
            title: NSLocalizedString("Player Tokens", comment: ""),
            graphics: colors.map { entry in
                PredefinedGraphic(
                    name: String(format: NSLocalizedString("%@ Player", comment: ""), entry.name),
                    size: playerSize,
                    image: playerImage(color: entry.color, symbol: entry.symbol))
            }),
        PredefinedGraphicCategory(
            title: NSLocalizedString("Pins", comment: ""),
            graphics: colors.map { entry in
                PredefinedGraphic(
                    name: String(format: NSLocalizedString("%@ Pin", comment: ""), entry.name),
                    size: pinSize,
                    image: pinImage(color: entry.color, symbol: entry.symbol))
            }),
    ]

    // MARK: - Maps

    /// A map from the asset catalog (an SVG with preserved vector data); the SVG's size
    /// gives the aspect ratio. Rasterized only when placed, see `image(displayedAt:)`.
    private static func map(name: String, asset: String, isOpaque: Bool = true) -> PredefinedGraphic? {
        guard let vector = UIImage(named: asset) else { return nil }
        return PredefinedGraphic(name: name, size: vector.size, image: vector, fillsScreen: true, isOpaque: isOpaque)
    }

    // MARK: - Drawing

    private static let playerSize = CGSize(width: 60, height: 60)
    private static let pinSize = CGSize(width: 44, height: 60)
    private static let outline = UIColor(white: 0, alpha: 0.35)

    private static func render(size: CGSize, drawing: () -> Void) -> UIImage {
        UIGraphicsBeginImageContextWithOptions(size, false, renderScale)
        defer { UIGraphicsEndImageContext() }
        drawing()
        return UIGraphicsGetImageFromCurrentImageContext() ?? UIImage()
    }

    /// Round token in the player's colour with a white person silhouette.
    private static func playerImage(color: UIColor, symbol: UIColor) -> UIImage {
        let size = playerSize
        return render(size: size) {
            let token = UIBezierPath(ovalIn: CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2))
            color.setFill()
            token.fill()

            UIGraphicsGetCurrentContext()?.saveGState()
            token.addClip()
            symbol.setFill()
            let w = size.width, h = size.height
            UIBezierPath(ovalIn: CGRect(x: w * 0.35, y: h * 0.18, width: w * 0.30, height: h * 0.30)).fill() // head
            UIBezierPath(ovalIn: CGRect(x: w * 0.20, y: h * 0.54, width: w * 0.60, height: h * 0.56)).fill() // shoulders
            UIGraphicsGetCurrentContext()?.restoreGState()

            UIColor.white.setStroke()
            token.lineWidth = 3
            token.stroke()
            let border = UIBezierPath(ovalIn: CGRect(origin: .zero, size: size).insetBy(dx: 0.75, dy: 0.75))
            outline.setStroke()
            border.lineWidth = 1.5
            border.stroke()
        }
    }

    /// Classic map pin: a circle tapering to a point at the bottom, with a white dot.
    private static func pinImage(color: UIColor, symbol: UIColor) -> UIImage {
        let size = pinSize
        return render(size: size) {
            let lineWidth: CGFloat = 1.5
            let radius = size.width / 2 - lineWidth
            let center = CGPoint(x: size.width / 2, y: radius + lineWidth)
            let tip = CGPoint(x: size.width / 2, y: size.height - lineWidth)

            // The sides are tangents from the tip to the circle.
            let distance = tip.y - center.y
            let theta = acos(radius / distance)
            let down = CGFloat.pi / 2
            let pin = UIBezierPath()
            pin.move(to: tip)
            pin.addArc(withCenter: center, radius: radius,
                       startAngle: down + theta, endAngle: down - theta + 2 * .pi, clockwise: true)
            pin.close()

            color.setFill()
            pin.fill()
            outline.setStroke()
            pin.lineWidth = lineWidth
            pin.lineJoinStyle = .round
            pin.stroke()

            let dotRadius = radius * 0.42
            symbol.setFill()
            UIBezierPath(ovalIn: CGRect(x: center.x - dotRadius, y: center.y - dotRadius,
                                        width: dotRadius * 2, height: dotRadius * 2)).fill()
        }
    }
}

/// Lets the user pick a predefined graphic, grouped by category.
class GraphicsPickerViewController: UITableViewController {

    var onPick: ((PredefinedGraphic) -> Void)?
    private let categories = PredefinedGraphics.categories
    private let cellIdentifier = "GraphicCell"

    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Add Graphic", comment: "")
        tableView.rowHeight = 64
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: cellIdentifier)
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return categories.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return categories[section].title
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return categories[section].graphics.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: cellIdentifier, for: indexPath)
        let graphic = categories[indexPath.section].graphics[indexPath.row]
        cell.textLabel?.text = graphic.name
        cell.imageView?.image = graphic.image.thumbnail(size: CGSize(width: 40, height: 40))
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        onPick?(categories[indexPath.section].graphics[indexPath.row])
    }
}
