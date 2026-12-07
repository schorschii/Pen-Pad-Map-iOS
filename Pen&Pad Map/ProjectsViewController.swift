//
//  ProjectsViewController.swift
//  Pen&Pad Map
//

import UIKit

/// Lists saved projects. Tapping one opens it; swiping deletes it.
class ProjectsViewController: UITableViewController {

    var onOpen: ((String) -> Void)?
    var onDelete: ((String) -> Void)?

    private let currentProjectID: String?
    private var projects: [ProjectSummary] = []
    private let cellIdentifier = "ProjectCell"
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    init(currentProjectID: String?) {
        self.currentProjectID = currentProjectID
        super.init(style: .plain)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Projekte", comment: "")
        tableView.rowHeight = 72
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .cancel, target: self, action: #selector(cancel))
        projects = ProjectStore.list()
        updateEmptyState()
    }

    private func updateEmptyState() {
        if projects.isEmpty {
            let label = UILabel()
            label.text = NSLocalizedString("Keine gespeicherten Projekte", comment: "")
            label.textAlignment = .center
            label.textColor = .gray
            tableView.backgroundView = label
        } else {
            tableView.backgroundView = nil
        }
    }

    @objc private func cancel() {
        dismiss(animated: true, completion: nil)
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return projects.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: cellIdentifier)
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: cellIdentifier)
        let project = projects[indexPath.row]
        cell.textLabel?.text = project.name
        cell.detailTextLabel?.text = dateFormatter.string(from: project.modified)
        cell.imageView?.image = UIImage(contentsOfFile: project.previewURL.path)?
            .thumbnail(size: CGSize(width: 56, height: 56))
        cell.accessoryType = project.id == currentProjectID ? .checkmark : .none
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let id = projects[indexPath.row].id
        let onOpen = self.onOpen
        dismiss(animated: true) { onOpen?(id) }
    }

    override func tableView(_ tableView: UITableView, titleForDeleteConfirmationButtonForRowAt indexPath: IndexPath) -> String? {
        return NSLocalizedString("Löschen", comment: "")
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        let project = projects[indexPath.row]
        do {
            try ProjectStore.delete(id: project.id)
        } catch {
            let alert = UIAlertController(
                title: NSLocalizedString("Löschen fehlgeschlagen", comment: ""),
                message: error.localizedDescription, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: ""), style: .default, handler: nil))
            present(alert, animated: true, completion: nil)
            return
        }
        projects.remove(at: indexPath.row)
        tableView.deleteRows(at: [indexPath], with: .automatic)
        updateEmptyState()
        onDelete?(project.id)
    }
}
