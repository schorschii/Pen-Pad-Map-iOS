//
//  LayersViewController.swift
//  Pen&Pad Map
//

import UIKit

/// Lists the map's layers (topmost first) and lets the user add, rename and remove them.
class LayersViewController: UITableViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    private weak var mapViewController: ViewController?
    private var layers: [LayerImageView] = []
    private let cellIdentifier = "LayerCell"

    init(mapViewController: ViewController) {
        self.mapViewController = mapViewController
        super.init(style: .plain)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Ebenen", comment: "")
        tableView.rowHeight = 64
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: cellIdentifier)
        navigationItem.leftBarButtonItem = editButtonItem
        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(done)),
            UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(addLayer)),
        ]
        reload()
    }

    private func reload() {
        layers = mapViewController?.layerViews ?? []
        tableView.reloadData()
        updateEmptyState()
    }

    private func updateEmptyState() {
        if layers.isEmpty {
            let label = UILabel()
            label.text = NSLocalizedString("Keine Ebenen vorhanden", comment: "")
            label.textAlignment = .center
            label.textColor = .gray
            tableView.backgroundView = label
            setEditing(false, animated: true)
        } else {
            tableView.backgroundView = nil
        }
        editButtonItem.isEnabled = !layers.isEmpty
    }

    @objc private func done() {
        dismiss(animated: true, completion: nil)
    }

    // MARK: - Adding

    @objc private func addLayer(_ sender: UIBarButtonItem) {
        let sheet = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Foto auswählen", comment: ""), style: .default, handler: { _ in
            self.pickPhoto(sender)
        }))
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Grafik hinzufügen", comment: ""), style: .default, handler: { _ in
            self.pickGraphic()
        }))
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Abbruch", comment: ""), style: .cancel, handler: nil))
        sheet.popoverPresentationController?.barButtonItem = sender
        present(sheet, animated: true, completion: nil)
    }

    private func pickGraphic() {
        let graphicsVC = GraphicsPickerViewController(style: .grouped)
        graphicsVC.onPick = { [weak self] graphic in
            guard let self = self else { return }
            self.mapViewController?.addLayer(graphic: graphic)
            self.reload()
            self.navigationController?.popViewController(animated: true)
        }
        navigationController?.pushViewController(graphicsVC, animated: true)
    }

    private func pickPhoto(_ sender: UIBarButtonItem) {
        let picker = UIImagePickerController()
        picker.delegate = self
        picker.allowsEditing = false
        picker.sourceType = .photoLibrary
        picker.modalPresentationStyle = .popover // popover on iPad, full screen on iPhone
        picker.popoverPresentationController?.barButtonItem = sender
        present(picker, animated: true, completion: nil)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        if let image = info[.originalImage] as? UIImage {
            mapViewController?.addLayer(image: image)
            reload()
        }
        picker.dismiss(animated: true, completion: nil)
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true, completion: nil)
    }

    // MARK: - Table

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return layers.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: cellIdentifier, for: indexPath)
        let layer = layers[indexPath.row]
        cell.textLabel?.text = layer.name
        cell.imageView?.image = layer.image?.thumbnail(size: CGSize(width: 48, height: 48))
        cell.accessoryView = lockButton(isLocked: layer.isLocked)
        return cell
    }

    /// 🔒 / 🔓 toggle shown at the right of each row.
    private func lockButton(isLocked: Bool) -> UIButton {
        let button = UIButton(type: .custom)
        button.frame = CGRect(x: 0, y: 0, width: 44, height: 44)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 22)
        button.setTitle(isLocked ? "🔒" : "🔓", for: .normal)
        button.alpha = isLocked ? 1 : 0.35
        button.accessibilityLabel = isLocked
            ? NSLocalizedString("Entsperren", comment: "")
            : NSLocalizedString("Sperren", comment: "")
        button.addTarget(self, action: #selector(toggleLock(_:)), for: .touchUpInside)
        return button
    }

    @objc private func toggleLock(_ sender: UIButton) {
        let point = sender.convert(CGPoint(x: sender.bounds.midX, y: sender.bounds.midY), to: tableView)
        guard let indexPath = tableView.indexPathForRow(at: point) else { return }
        let layer = layers[indexPath.row]
        layer.isLocked.toggle()
        mapViewController?.markDirty()
        tableView.cellForRow(at: indexPath)?.accessoryView = lockButton(isLocked: layer.isLocked)
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        rename(at: indexPath)
    }

    private func rename(at indexPath: IndexPath) {
        let layer = layers[indexPath.row]
        let alert = UIAlertController(
            title: NSLocalizedString("Ebene umbenennen", comment: ""),
            message: nil,
            preferredStyle: .alert)
        alert.addTextField { textField in
            textField.text = layer.name
            textField.placeholder = NSLocalizedString("Name", comment: "")
            textField.clearButtonMode = .whileEditing
            textField.autocapitalizationType = .sentences
        }
        alert.addAction(UIAlertAction(title: NSLocalizedString("Abbruch", comment: ""), style: .cancel, handler: nil))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Speichern", comment: ""), style: .default, handler: { [weak self, weak alert] _ in
            let newName = alert?.textFields?.first?.text?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard let self = self, !newName.isEmpty, newName != layer.name,
                  let row = self.layers.firstIndex(where: { $0 === layer }) else { return }
            layer.name = newName
            self.mapViewController?.markDirty()
            self.tableView.reloadRows(at: [IndexPath(row: row, section: 0)], with: .none)
        }))
        present(alert, animated: true, completion: nil)
    }

    // MARK: - Reordering

    override func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        return true
    }

    override func tableView(_ tableView: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        guard sourceIndexPath != destinationIndexPath else { return }
        let layer = layers.remove(at: sourceIndexPath.row)
        layers.insert(layer, at: destinationIndexPath.row)
        // The list is topmost first: stack the views from the bottom up so the map
        // matches it. The background stays behind, as it is never brought forward.
        for view in layers.reversed() {
            view.superview?.bringSubviewToFront(view)
        }
        mapViewController?.markDirty()
    }

    override func tableView(_ tableView: UITableView, titleForDeleteConfirmationButtonForRowAt indexPath: IndexPath) -> String? {
        return NSLocalizedString("Entfernen", comment: "")
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        layers[indexPath.row].removeFromSuperview()
        layers.remove(at: indexPath.row)
        mapViewController?.markDirty()
        tableView.deleteRows(at: [indexPath], with: .automatic)
        updateEmptyState()
    }
}
