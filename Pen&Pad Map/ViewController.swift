//
//  ViewController.swift
//  Pen&Pad Map
//
//  Created by Georg on 06.04.19.
//  Copyright © 2019 Georg Sieber. All rights reserved.
//

import UIKit

class ViewController: UIViewController, UIGestureRecognizerDelegate {

    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .lightContent
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: NSLocalizedString("Layers", comment: ""),
            style: .plain, target: self, action: #selector(btnLayersClick))
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: NSLocalizedString("Projects", comment: ""),
            style: .plain, target: self, action: #selector(btnProjectsClick))
        updateTitle()
        if let lastID = UserDefaults.standard.string(forKey: lastProjectKey) {
            openProject(id: lastID, reportErrors: false)
        }
    }

    @IBOutlet weak var imgBg: UIImageView!
    @IBOutlet var mainViewContainer: UIView!
    var lastView : UIView?

    // MARK: - Layers

    /// All user-added layers, topmost first (excludes the background image).
    var layerViews: [LayerImageView] {
        return mainViewContainer.subviews.reversed().compactMap { $0 as? LayerImageView }
    }

    /// Used to give new layers a unique default name ("Layer 1", "Layer 2", …).
    private var layerCounter = 0

    @objc func btnLayersClick(_ sender: UIBarButtonItem) {
        let layersVC = LayersViewController(mapViewController: self)
        let nav = UINavigationController.sheet(rootViewController: layersVC)
        present(nav, animated: true, completion: nil)
    }

    /// Places a newly picked image on top of the map, scaled to fit the screen width.
    func addLayer(image: UIImage) {
        let screenSize = UIScreen.main.bounds
        var finalWidth = image.size.width
        var finalHeight = image.size.height
        if(image.size.width > screenSize.width) {
            finalWidth = screenSize.width
            finalHeight *= (screenSize.width / image.size.width)
        }

        layerCounter += 1
        let newImg = makeLayerView(
            image: image,
            name: String(format: NSLocalizedString("Layer %d", comment: ""), layerCounter))
        newImg.frame = CGRect(x: 0, y: 70, width: finalWidth, height: finalHeight)
        mainViewContainer.addSubview(newImg)
        markDirty()
    }

    /// Places a predefined graphic in the middle of the map. Maps are scaled to the largest
    /// size that fits the map view; other graphics keep their natural size (shrunk if too big).
    func addLayer(graphic: PredefinedGraphic) {
        let fit = min(mainViewContainer.bounds.width / graphic.size.width,
                      mainViewContainer.bounds.height / graphic.size.height)
        let scale = graphic.fillsScreen ? fit : min(1, fit)
        let size = CGSize(width: graphic.size.width * scale, height: graphic.size.height * scale)
        let newImg = makeLayerView(image: graphic.image(displayedAt: size), name: uniqueLayerName(graphic.name))
        newImg.bounds = CGRect(origin: .zero, size: size)
        newImg.center = CGPoint(x: mainViewContainer.bounds.midX, y: mainViewContainer.bounds.midY)
        mainViewContainer.addSubview(newImg)
        markDirty()
    }

    /// Returns `base`, or "base 2", "base 3", … if layers with that name already exist.
    private func uniqueLayerName(_ base: String) -> String {
        let names = Set(layerViews.map { $0.name })
        guard names.contains(base) else { return base }
        var number = 2
        while names.contains("\(base) \(number)") { number += 1 }
        return "\(base) \(number)"
    }

    private func makeLayerView(image: UIImage, name: String, imageID: String = UUID().uuidString) -> LayerImageView {
        let newImg = LayerImageView(imageID: imageID)
        newImg.name = name
        newImg.image = image
        newImg.isUserInteractionEnabled = true
        let longpressG = UILongPressGestureRecognizer(target: self, action: #selector(self.longpress))
        let panG = UIPanGestureRecognizer(target:self, action:#selector(self.pan))
        let pinchG = UIPinchGestureRecognizer(target:self, action:#selector(self.pinch))
        let rotateG = UIRotationGestureRecognizer(target:self, action:#selector(self.rotate))
        longpressG.delegate = self
        panG.delegate = self
        pinchG.delegate = self
        rotateG.delegate = self
        newImg.addGestureRecognizer(longpressG)
        newImg.addGestureRecognizer(panG)
        newImg.addGestureRecognizer(pinchG)
        newImg.addGestureRecognizer(rotateG)
        return newImg
    }

    // MARK: - Projects

    private let lastProjectKey = "lastProjectID"
    /// Remembered across launches, so the last saved or opened project is reopened at start.
    private var currentProjectID: String? {
        didSet { UserDefaults.standard.set(currentProjectID, forKey: lastProjectKey) }
    }
    private var currentProjectName: String?
    /// True when the map has changes that are not saved in the current project.
    private(set) var isDirty = false

    func markDirty() {
        isDirty = true
    }

    private func updateTitle() {
        navigationItem.title = currentProjectName ?? NSLocalizedString("Map", comment: "")
    }

    @objc func btnProjectsClick(_ sender: UIBarButtonItem) {
        let info = Bundle.main.infoDictionary
        let appName = info?["CFBundleDisplayName"] as? String ?? info?["CFBundleName"] as? String ?? "Pen&Pad Map"
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        let sheet = UIAlertController(
            title: appName,
            message: String(format: NSLocalizedString("Version %@ (%@)", comment: ""), version, build),
            preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Save", comment: ""), style: .default, handler: { _ in
            if let id = self.currentProjectID, let name = self.currentProjectName {
                self.saveProject(id: id, name: name)
            } else {
                self.askForProjectName { name in self.saveProject(id: UUID().uuidString, name: name) }
            }
        }))
        if currentProjectID != nil {
            sheet.addAction(UIAlertAction(title: NSLocalizedString("Save As…", comment: ""), style: .default, handler: { _ in
                self.askForProjectName { name in self.saveProject(id: UUID().uuidString, name: name) }
            }))
        }
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Open…", comment: ""), style: .default, handler: { _ in
            self.showProjectList()
        }))
        sheet.addAction(UIAlertAction(title: NSLocalizedString("New Project", comment: ""), style: .default, handler: { _ in
            self.confirmDiscardChanges { self.newProject() }
        }))
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Save as Image", comment: ""), style: .default, handler: { _ in
            self.saveAsImage()
        }))
        sheet.addAction(UIAlertAction(title: NSLocalizedString("https://georg-sieber.de", comment: ""), style: .default, handler: { _ in
            if let url = URL(string: "https://georg-sieber.de") {
                UIApplication.shared.open(url)
            }
        }))
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel, handler: nil))
        sheet.popoverPresentationController?.barButtonItem = sender
        present(sheet, animated: true, completion: nil)
    }

    private func askForProjectName(completion: @escaping (String) -> Void) {
        let alert = UIAlertController(
            title: NSLocalizedString("Save Project", comment: ""),
            message: nil,
            preferredStyle: .alert)
        alert.addTextField { textField in
            textField.text = self.currentProjectName
            textField.placeholder = NSLocalizedString("Project Name", comment: "")
            textField.clearButtonMode = .whileEditing
            textField.autocapitalizationType = .sentences
        }
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel, handler: nil))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Save", comment: ""), style: .default, handler: { [weak alert] _ in
            let name = alert?.textFields?.first?.text?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            completion(name.isEmpty ? NSLocalizedString("Untitled Project", comment: "") : name)
        }))
        present(alert, animated: true, completion: nil)
    }

    private func saveProject(id: String, name: String) {
        do {
            try ProjectStore.save(
                id: id, name: name,
                layers: layerViews.reversed(), // stored bottom to top
                preview: mainViewContainer.asImage())
            currentProjectID = id
            currentProjectName = name
            isDirty = false
            updateTitle()
        } catch {
            showError(title: NSLocalizedString("Saving Failed", comment: ""), error: error)
        }
    }

    private func showProjectList() {
        let projectsVC = ProjectsViewController(currentProjectID: currentProjectID)
        projectsVC.onOpen = { [weak self] id in
            self?.confirmDiscardChanges { self?.openProject(id: id) }
        }
        projectsVC.onDelete = { [weak self] id in
            guard let self = self, id == self.currentProjectID else { return }
            // The open project was deleted: keep the layers on screen, but as unsaved work.
            self.currentProjectID = nil
            self.currentProjectName = nil
            self.markDirty()
            self.updateTitle()
        }
        let nav = UINavigationController.sheet(rootViewController: projectsVC)
        present(nav, animated: true, completion: nil)
    }

    private func openProject(id: String, reportErrors: Bool = true) {
        do {
            let project = try ProjectStore.load(id: id)
            removeAllLayers()
            for layer in project.layers { // bottom to top
                let view = makeLayerView(image: layer.image, name: layer.state.name, imageID: layer.state.imageID)
                view.bounds = CGRect(origin: .zero, size: layer.state.size)
                view.center = layer.state.center
                view.transform = layer.state.transform
                view.isLocked = layer.state.locked ?? false
                mainViewContainer.addSubview(view)
            }
            layerCounter = project.layers.count
            currentProjectID = id
            currentProjectName = project.name
            isDirty = false
            updateTitle()
        } catch {
            if reportErrors {
                showError(title: NSLocalizedString("Opening Failed", comment: ""), error: error)
            } else {
                // E.g. the remembered project was deleted: start with an empty map instead.
                currentProjectID = nil
            }
        }
    }

    private func newProject() {
        removeAllLayers()
        layerCounter = 0
        currentProjectID = nil
        currentProjectName = nil
        isDirty = false
        updateTitle()
    }

    private func removeAllLayers() {
        layerViews.forEach { $0.removeFromSuperview() }
    }

    /// Runs `action` right away, or after the user agrees to drop unsaved changes.
    private func confirmDiscardChanges(then action: @escaping () -> Void) {
        guard isDirty && !layerViews.isEmpty else {
            action()
            return
        }
        let alert = UIAlertController(
            title: NSLocalizedString("Unsaved Changes", comment: ""),
            message: NSLocalizedString("Your current changes will be lost.", comment: ""),
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel, handler: nil))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Discard", comment: ""), style: .destructive, handler: { _ in
            action()
        }))
        // The project list may still be on screen; present on top of whatever is showing.
        (presentedViewController ?? self).present(alert, animated: true, completion: nil)
    }

    private func showError(title: String, error: Error) {
        let alert = UIAlertController(title: title, message: error.localizedDescription, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: ""), style: .default, handler: nil))
        present(alert, animated: true, completion: nil)
    }

    // MARK: - Export & gestures

    /// Saves a screenshot of the map (background and layers) to the photo library.
    private func saveAsImage() {
        UIImageWriteToSavedPhotosAlbum(mainViewContainer.asImage(), nil, nil, nil)
        let alert = UIAlertController(
            title: NSLocalizedString("Saved as Image", comment: ""),
            message: NSLocalizedString("", comment: ""),
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: ""), style: .default, handler: { (_) in
        }))
        self.present(alert, animated: true, completion: nil)
    }

    /// Single tap anywhere on the map toggles fullscreen (navigation bar and status bar hidden).
    @IBAction func tableTap(_ sender: UITapGestureRecognizer) {
        guard let nav = navigationController else { return }
        nav.setNavigationBarHidden(!nav.isNavigationBarHidden, animated: true)
        UIView.animate(withDuration: 0.25) {
            self.setNeedsStatusBarAppearanceUpdate()
        }
    }

    override var prefersStatusBarHidden: Bool {
        return navigationController?.isNavigationBarHidden ?? false
    }

    override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation {
        return .fade
    }

    @objc func longpress(sender:UILongPressGestureRecognizer) {
        if(sender.state == .began) {
            let layer = sender.view as? LayerImageView
            let alert = UIAlertController(
                title: layer?.name ?? NSLocalizedString("Selected Object", comment: ""),
                message: NSLocalizedString("", comment: ""),
                preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel, handler: { (_) in
            }))
            if let layer = layer {
                let title = layer.isLocked
                    ? NSLocalizedString("Unlock", comment: "")
                    : NSLocalizedString("Lock", comment: "")
                alert.addAction(UIAlertAction(title: title, style: .default, handler: { _ in
                    layer.isLocked.toggle()
                    self.markDirty()
                }))
            }
            alert.addAction(UIAlertAction(title: NSLocalizedString("Bring to Front", comment: ""), style: .default, handler: { (_) in
                if(sender.view != nil) {
                    self.mainViewContainer.bringSubviewToFront(sender.view!)
                    self.markDirty()
                }
            }))
            alert.addAction(UIAlertAction(title: NSLocalizedString("Send to Back", comment: ""), style: .default, handler: { (_) in
                if(sender.view != nil) {
                    self.mainViewContainer.sendSubviewToBack(sender.view!)
                    self.mainViewContainer.sendSubviewToBack(self.imgBg)
                    self.markDirty()
                }
            }))
            alert.addAction(UIAlertAction(title: NSLocalizedString("Remove", comment: ""), style: .destructive, handler: { (_) in
                if(sender.view != nil) {
                    sender.view!.removeFromSuperview()
                    self.markDirty()
                }
            }))
            self.present(alert, animated: true, completion: nil)
        }
    }

    var initialCenter = CGPoint()
    @objc func pan(sender:UIPanGestureRecognizer) {
        let piece = sender.view!
        lastView = piece
        let translation = sender.translation(in: piece.superview)
        if sender.state == .began {
            initialCenter = piece.center
        } else if sender.state != .cancelled {
            let newCenter = CGPoint(x: initialCenter.x + translation.x, y: initialCenter.y + translation.y)
            piece.center = newCenter
        } else {
            piece.center = initialCenter
        }
        if sender.state == .ended {
            markDirty()
        }
        //NSLog(initialCenter.debugDescription)
    }

    @objc func pinch(sender:UIPinchGestureRecognizer) {
        sender.view?.transform = (sender.view?.transform.scaledBy(x:sender.scale, y:sender.scale))!
        sender.scale = 1
        if sender.state == .ended {
            markDirty()
        }
        //NSLog((sender.scale.description))
    }

    var lastRotation: CGFloat = 0
    @objc func rotate(sender:UIRotationGestureRecognizer) {
        if sender.state == .began {
            sender.rotation = lastRotation
        } else if sender.state == .changed {
            sender.view?.transform = (sender.view?.transform.rotated(by: sender.rotation))!
            sender.rotation = 0
        } else if sender.state == .ended {
            lastRotation = sender.rotation
            markDirty()
        }
        //NSLog((originalRotation.description))
    }

    /// Locked layers ignore move, pinch and rotate; long press (the layer menu) still works.
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if let layer = gestureRecognizer.view as? LayerImageView, layer.isLocked {
            return gestureRecognizer is UILongPressGestureRecognizer
        }
        return true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer)
        -> Bool {
            // If the gesture recognizers are on diferent views, do not allow
            // simultaneous recognition.
            if gestureRecognizer.view != otherGestureRecognizer.view {
                return false
            }
            // If either gesture recognizer is a long press, do not allow
            // simultaneous recognition.
            if gestureRecognizer is UILongPressGestureRecognizer ||
                otherGestureRecognizer is UILongPressGestureRecognizer {
                return false
            }
            return true
    }

}

/// An image placed on the map, with a user-editable name.
class LayerImageView: UIImageView {
    var name = ""
    /// A locked layer cannot be moved, scaled or rotated.
    var isLocked = false
    /// Stable identifier of the image file when the layer is saved in a project.
    let imageID: String

    init(imageID: String) {
        self.imageID = imageID
        super.init(frame: .zero)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

extension UIView {
    // Using a function since `var image` might conflict with an existing variable
    // (like on `UIImageView`)
    func asImage() -> UIImage {
        if #available(iOS 10.0, *) {
            let renderer = UIGraphicsImageRenderer(bounds: bounds)
            return renderer.image { rendererContext in
                layer.render(in: rendererContext.cgContext)
            }
        } else {
            UIGraphicsBeginImageContext(self.frame.size)
            self.layer.render(in:UIGraphicsGetCurrentContext()!)
            let image = UIGraphicsGetImageFromCurrentImageContext()
            UIGraphicsEndImageContext()
            return UIImage(cgImage: image!.cgImage!)
        }
    }
}

extension UINavigationController {
    /// Navigation controller for the app's sheets. Before iOS 26 it gets an opaque dark bar
    /// with white buttons, matching the main screen; on iOS 26 and later the system's
    /// Liquid Glass bar is left as is.
    static func sheet(rootViewController: UIViewController) -> UINavigationController {
        let nav = UINavigationController(rootViewController: rootViewController)
        let bar = nav.navigationBar
        if #available(iOS 26.0, *) {
            // Keep the default glass bar and button colours: they adapt to the content
            // behind them, and white text would be unreadable on the light glass.
        } else if #available(iOS 13.0, *) {
            bar.tintColor = .white
            // Since iOS 15 the bar is transparent at the top of a list by default
            // ("scroll edge"), which put the white buttons on the white table.
            // Use the same opaque dark look in every state.
            let appearance = UINavigationBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor(white: 0.1, alpha: 1)
            appearance.titleTextAttributes = [.foregroundColor: UIColor.white]
            appearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
            bar.standardAppearance = appearance
            bar.compactAppearance = appearance
            bar.scrollEdgeAppearance = appearance
            if #available(iOS 15.0, *) {
                bar.compactScrollEdgeAppearance = appearance
            }
        } else {
            bar.tintColor = .white
            bar.barStyle = .black
        }
        nav.modalPresentationStyle = .formSheet
        return nav
    }
}

extension UIImage {
    /// Aspect-fit copy of the image centered in a canvas of `size`.
    func thumbnail(size: CGSize) -> UIImage? {
        UIGraphicsBeginImageContextWithOptions(size, false, 0)
        defer { UIGraphicsEndImageContext() }
        let scale = min(size.width / self.size.width, size.height / self.size.height)
        let drawSize = CGSize(width: self.size.width * scale, height: self.size.height * scale)
        draw(in: CGRect(
            x: (size.width - drawSize.width) / 2,
            y: (size.height - drawSize.height) / 2,
            width: drawSize.width, height: drawSize.height))
        return UIGraphicsGetImageFromCurrentImageContext()
    }
}
