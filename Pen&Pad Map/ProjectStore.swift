//
//  ProjectStore.swift
//  Pen&Pad Map
//

import UIKit

/// Saved state of one layer. Geometry is stored as bounds size + center + transform,
/// because a view's frame is undefined once it is rotated or scaled.
struct LayerState: Codable {
    var name: String
    var imageID: String
    var imageFile: String
    var center: CGPoint
    var size: CGSize
    var transform: CGAffineTransform
    /// Optional so projects saved before locking existed still load.
    var locked: Bool?
}

/// Contents of a project's project.json. Layers are ordered bottom to top.
struct ProjectFile: Codable {
    var name: String
    var modified: Date
    var layers: [LayerState]
}

struct ProjectSummary {
    let id: String
    let name: String
    let modified: Date
    let previewURL: URL
}

struct LoadedProject {
    let name: String
    let layers: [(state: LayerState, image: UIImage)]
}

enum ProjectStoreError: LocalizedError {
    case missingImage(String)

    var errorDescription: String? {
        switch self {
        case .missingImage(let layerName):
            return String(format: NSLocalizedString("The image of layer “%@” is missing.", comment: ""), layerName)
        }
    }
}

/// Stores each project as a folder in Documents/Projects/<id>/ holding
/// project.json, one image file per layer and a preview.jpg.
enum ProjectStore {

    private static let fileManager = FileManager.default

    static var rootURL: URL {
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("Projects", isDirectory: true)
    }

    private static func folderURL(id: String) -> URL {
        return rootURL.appendingPathComponent(id, isDirectory: true)
    }

    private static func manifestURL(id: String) -> URL {
        return folderURL(id: id).appendingPathComponent("project.json")
    }

    /// All saved projects, most recently modified first. Unreadable folders are skipped.
    static func list() -> [ProjectSummary] {
        let ids = (try? fileManager.contentsOfDirectory(atPath: rootURL.path)) ?? []
        let projects: [ProjectSummary] = ids.compactMap { id in
            guard let data = try? Data(contentsOf: manifestURL(id: id)),
                  let file = try? JSONDecoder().decode(ProjectFile.self, from: data) else { return nil }
            return ProjectSummary(
                id: id, name: file.name, modified: file.modified,
                previewURL: folderURL(id: id).appendingPathComponent("preview.jpg"))
        }
        return projects.sorted { $0.modified > $1.modified }
    }

    /// Writes the project. `layers` must be ordered bottom to top.
    /// Image files that already exist are not rewritten; files of removed layers are deleted.
    static func save(id: String, name: String, layers: [LayerImageView], preview: UIImage) throws {
        let folder = folderURL(id: id)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: nil)

        var states: [LayerState] = []
        for layer in layers {
            guard let image = layer.image else { continue }
            let hasAlpha = image.hasAlpha
            let fileName = layer.imageID + (hasAlpha ? ".png" : ".jpg")
            let fileURL = folder.appendingPathComponent(fileName)
            if !fileManager.fileExists(atPath: fileURL.path) {
                // JPEG keeps the orientation flag; PNG does not, so draw it upright first.
                let data = hasAlpha
                    ? image.upright().pngData()
                    : image.jpegData(compressionQuality: 0.9)
                try data?.write(to: fileURL, options: .atomic)
            }
            states.append(LayerState(
                name: layer.name, imageID: layer.imageID, imageFile: fileName,
                center: layer.center, size: layer.bounds.size, transform: layer.transform,
                locked: layer.isLocked))
        }

        if let previewData = preview.thumbnail(size: CGSize(width: 240, height: 240))?.jpegData(compressionQuality: 0.8) {
            try previewData.write(to: folder.appendingPathComponent("preview.jpg"), options: .atomic)
        }

        let manifest = ProjectFile(name: name, modified: Date(), layers: states)
        try JSONEncoder().encode(manifest).write(to: manifestURL(id: id), options: .atomic)

        // Remove image files of layers that no longer exist.
        let keep = Set(states.map { $0.imageFile } + ["project.json", "preview.jpg"])
        for file in try fileManager.contentsOfDirectory(atPath: folder.path) where !keep.contains(file) {
            try? fileManager.removeItem(at: folder.appendingPathComponent(file))
        }
    }

    static func load(id: String) throws -> LoadedProject {
        let folder = folderURL(id: id)
        let file = try JSONDecoder().decode(ProjectFile.self, from: Data(contentsOf: manifestURL(id: id)))
        let layers: [(state: LayerState, image: UIImage)] = try file.layers.map { state in
            guard let image = UIImage(contentsOfFile: folder.appendingPathComponent(state.imageFile).path) else {
                throw ProjectStoreError.missingImage(state.name)
            }
            return (state, image)
        }
        return LoadedProject(name: file.name, layers: layers)
    }

    static func delete(id: String) throws {
        try fileManager.removeItem(at: folderURL(id: id))
    }
}

private extension UIImage {
    var hasAlpha: Bool {
        guard let alpha = cgImage?.alphaInfo else { return false }
        return alpha == .first || alpha == .last || alpha == .premultipliedFirst || alpha == .premultipliedLast
    }

    /// Copy with `imageOrientation == .up`, so formats without orientation metadata display correctly.
    func upright() -> UIImage {
        guard imageOrientation != .up else { return self }
        UIGraphicsBeginImageContextWithOptions(size, false, scale)
        defer { UIGraphicsEndImageContext() }
        draw(in: CGRect(origin: .zero, size: size))
        return UIGraphicsGetImageFromCurrentImageContext() ?? self
    }
}
