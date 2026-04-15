import SwiftUI
import AppKit

struct FileTableView: NSViewRepresentable {
    let items: [FileItem]
    @Binding var selectedIndex: Int?
    @Binding var selectedItem: FileItem?
    let onDoubleClick: (FileItem) -> Void
    let onDropFiles: ([URL], FilePaneViewModel) -> Bool
    let onFocus: () -> Void
    let onNavigateUp: () -> Void
    @ObservedObject var viewModel: FilePaneViewModel

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder

        let tableView = NSTableView()
        tableView.style = .plain
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.dataSource = context.coordinator
        tableView.delegate = context.coordinator
        tableView.doubleAction = #selector(Coordinator.onDoubleClick)
        tableView.target = context.coordinator
        tableView.rowHeight = 24
        tableView.selectionHighlightStyle = .regular
        tableView.allowsMultipleSelection = false
        tableView.allowsEmptySelection = true
        tableView.backgroundColor = .clear
        tableView.registerForDraggedTypes([.fileURL])

        let nameCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name"))
        nameCol.title = AppConstants.columnName
        nameCol.width = 280
        nameCol.minWidth = 150

        let sizeCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("size"))
        sizeCol.title = AppConstants.columnSize
        sizeCol.width = 100
        sizeCol.minWidth = 80

        let dateCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("date"))
        dateCol.title = AppConstants.columnDate
        dateCol.width = 160
        dateCol.minWidth = 100

        tableView.addTableColumn(nameCol)
        tableView.addTableColumn(sizeCol)
        tableView.addTableColumn(dateCol)
        tableView.menu = context.coordinator.buildContextMenu()

        scrollView.documentView = tableView
        context.coordinator.tableView = tableView

        // 注册键盘监听
        context.coordinator.setupKeyMonitor(navigateUp: onNavigateUp)

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let tableView = scrollView.documentView as? NSTableView else { return }
        context.coordinator.parent = self

        let oldIDs = context.coordinator.items.map(\.id)
        let newIDs = items.map(\.id)
        if oldIDs != newIDs {
            context.coordinator.items = items
            tableView.reloadData()
        }

        if let idx = selectedIndex, idx < items.count {
            if tableView.selectedRow != idx {
                tableView.selectRowIndexes(IndexSet(integer: idx), byExtendingSelection: false)
                tableView.scrollRowToVisible(idx)
            }
        } else {
            if tableView.selectedRow >= 0 {
                tableView.selectRowIndexes(IndexSet(), byExtendingSelection: false)
            }
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate {
        var parent: FileTableView
        var items: [FileItem]
        weak var tableView: NSTableView?
        private var keyMonitor: Any?
        private var copiedURLs: [URL] = []

        init(_ parent: FileTableView) {
            self.parent = parent
            self.items = parent.items
        }

        deinit {
            if let monitor = keyMonitor {
                NSEvent.removeMonitor(monitor)
            }
        }

        // MARK: 键盘监听

        func setupKeyMonitor(navigateUp: @escaping () -> Void) {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self = self, let tv = self.tableView else { return event }

                // 只在 tableView 是 first responder 时响应
                guard let window = tv.window,
                      window.firstResponder === tv || (window.firstResponder as? NSView)?.isDescendant(of: tv) == true else {
                    return event
                }

                switch event.keyCode {
                case 49: // Space
                    self.quickLookSelected()
                    return nil
                case 51: // Backspace
                    navigateUp()
                    return nil
                default:
                    break
                }
                return event
            }
        }

        // MARK: DataSource

        func numberOfRows(in tableView: NSTableView) -> Int {
            items.count
        }

        // MARK: Delegate

        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            guard row < items.count else { return nil }
            let item = items[row]
            let cellId = NSUserInterfaceItemIdentifier("Cell_\(tableColumn?.identifier.rawValue ?? "x")")

            let cell = (tableView.makeView(withIdentifier: cellId, owner: nil) as? NSTableCellView)
                ?? NSTableCellView()
            cell.identifier = cellId
            cell.subviews.forEach { $0.removeFromSuperview() }

            let columnId = tableColumn?.identifier.rawValue ?? ""

            switch columnId {
            case "name":
                let iconView = NSImageView()
                iconView.translatesAutoresizingMaskIntoConstraints = false
                iconView.image = item.icon
                iconView.imageScaling = .scaleProportionallyUpOrDown

                let label = NSTextField(labelWithString: item.name)
                label.translatesAutoresizingMaskIntoConstraints = false
                label.font = NSFont.systemFont(ofSize: AppConstants.fileNameFontSize)
                label.lineBreakMode = .byTruncatingMiddle

                cell.addSubview(iconView)
                cell.addSubview(label)
                NSLayoutConstraint.activate([
                    iconView.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6),
                    iconView.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                    iconView.widthAnchor.constraint(equalToConstant: 18),
                    iconView.heightAnchor.constraint(equalToConstant: 18),
                    label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6),
                    label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6),
                    label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                ])

            case "size":
                let label = NSTextField(labelWithString: item.displaySize)
                label.translatesAutoresizingMaskIntoConstraints = false
                label.font = NSFont.monospacedDigitSystemFont(ofSize: AppConstants.detailFontSize, weight: .regular)
                label.textColor = .secondaryLabelColor
                label.alignment = .right
                cell.addSubview(label)
                NSLayoutConstraint.activate([
                    label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
                    label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                ])

            case "date":
                let label = NSTextField(labelWithString: item.displayDate)
                label.translatesAutoresizingMaskIntoConstraints = false
                label.font = NSFont.monospacedDigitSystemFont(ofSize: AppConstants.detailFontSize, weight: .regular)
                label.textColor = .secondaryLabelColor
                cell.addSubview(label)
                NSLayoutConstraint.activate([
                    label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 8),
                    label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
                    label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                ])

            default:
                break
            }
            return cell
        }

        func tableViewSelectionDidChange(_ notification: Notification) {
            guard let tableView = tableView else { return }
            let row = tableView.selectedRow
            parent.onFocus()
            if row >= 0, row < items.count {
                parent.selectedIndex = row
                parent.selectedItem = items[row]
            } else {
                parent.selectedIndex = nil
                parent.selectedItem = nil
            }
        }

        @objc func onDoubleClick() {
            guard let tableView = tableView else { return }
            let row = tableView.clickedRow
            guard row >= 0, row < items.count else { return }
            parent.onDoubleClick(items[row])
        }

        // MARK: Quick Look

        func quickLookSelected() {
            guard let item = parent.selectedItem else { return }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/qlmanage")
            process.arguments = ["-p", item.url.path]
            try? process.run()
        }

        // MARK: Context Menu

        func buildContextMenu() -> NSMenu {
            let menu = NSMenu()
            menu.delegate = self

            let menuItems: [(String, Selector, String)] = [
                ("打开", #selector(contextOpen), ""),
                ("---", #selector(doNothing), ""),
                ("拷贝", #selector(contextCopy), "c"),
                ("粘贴", #selector(contextPaste), "v"),
                ("复制路径", #selector(contextCopyPath), ""),
                ("---", #selector(doNothing), ""),
                ("新建文件夹", #selector(contextNewFolder), ""),
                ("重命名", #selector(contextRename), ""),
                ("---", #selector(doNothing), ""),
                ("移至废纸篓", #selector(contextTrash), ""),
            ]

            for (title, action, key) in menuItems {
                if title == "---" {
                    menu.addItem(NSMenuItem.separator())
                } else {
                    let menuItem = NSMenuItem(title: title, action: action, keyEquivalent: key)
                    menuItem.target = self
                    menu.addItem(menuItem)
                }
            }
            return menu
        }

        @objc func doNothing() {}

        func menuNeedsUpdate(_ menu: NSMenu) {
            guard let tableView = tableView else { return }
            let row = tableView.clickedRow
            if row >= 0, row < items.count {
                tableView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
                parent.selectedIndex = row
                parent.selectedItem = items[row]
            }
        }

        @objc private func contextOpen() {
            guard let item = parent.selectedItem else { return }
            parent.onDoubleClick(item)
        }

        @objc private func contextCopy() {
            guard let item = parent.selectedItem else { return }
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setData(item.url.dataRepresentation, forType: .fileURL)
            pb.setString(item.url.path, forType: .string)
            copiedURLs = [item.url]
        }

        @objc private func contextPaste() {
            guard !copiedURLs.isEmpty else { return }
            let urls = copiedURLs
            let vm = parent.viewModel
            Task { @MainActor in
                let destDir = vm.currentPath
                for sourceURL in urls {
                    do {
                        _ = try await FileService.copyItem(from: sourceURL, to: destDir)
                    } catch {
                        vm.errorMessage = "粘贴失败: \(error.localizedDescription)"
                    }
                }
                vm.loadDirectory()
            }
        }

        @objc private func contextCopyPath() {
            guard let item = parent.selectedItem else { return }
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(item.url.path, forType: .string)
        }

        @objc private func contextNewFolder() {
            let alert = NSAlert()
            alert.messageText = "新建文件夹"
            alert.informativeText = "请输入文件夹名称："
            alert.addButton(withTitle: "创建")
            alert.addButton(withTitle: "取消")

            let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
            input.stringValue = "未命名文件夹"
            alert.accessoryView = input

            guard let window = NSApp.keyWindow else { return }
            alert.beginSheetModal(for: window) { response in
                if response == .alertFirstButtonReturn {
                    let name = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return }
                    Task { @MainActor in
                        await self.parent.viewModel.createFolder(name: name)
                    }
                }
            }
        }

        @objc private func contextRename() {
            guard let item = parent.selectedItem else { return }
            let alert = NSAlert()
            alert.messageText = "重命名"
            alert.informativeText = "请输入新名称："
            alert.addButton(withTitle: "确定")
            alert.addButton(withTitle: "取消")

            let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
            input.stringValue = item.name
            alert.accessoryView = input

            guard let window = NSApp.keyWindow else { return }
            alert.beginSheetModal(for: window) { response in
                if response == .alertFirstButtonReturn {
                    let newName = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !newName.isEmpty, newName != item.name else { return }
                    Task { @MainActor in
                        await self.parent.viewModel.renameSelectedItem(to: newName)
                    }
                }
            }
        }

        @objc private func contextTrash() {
            guard parent.selectedItem != nil else { return }
            Task { @MainActor in
                await self.parent.viewModel.deleteSelectedItem()
                if let error = self.parent.viewModel.errorMessage {
                    self.parent.viewModel.errorMessage = nil

                    let alert = NSAlert()
                    alert.messageText = "无法移至废纸篓"
                    alert.informativeText = error + "\n\n是否永久删除该文件？"
                    alert.addButton(withTitle: "永久删除")
                    alert.addButton(withTitle: "取消")
                    alert.alertStyle = .warning

                    guard let window = NSApp.keyWindow else { return }
                    alert.beginSheetModal(for: window) { response in
                        if response == .alertFirstButtonReturn {
                            Task { @MainActor in
                                await self.parent.viewModel.permanentDeleteSelectedItem()
                            }
                        }
                    }
                }
            }
        }

        // MARK: Drag & Drop

        func tableView(_ tableView: NSTableView, writeRowsWith rowIndexes: IndexSet, to pboard: NSPasteboard) -> Bool {
            guard let first = rowIndexes.first, first < items.count else { return false }
            let item = items[first]
            pboard.clearContents()
            pboard.setData(item.url.dataRepresentation, forType: .fileURL)
            return true
        }

        func tableView(_ tableView: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int, proposedDropOperation dropOperation: NSTableView.DropOperation) -> NSDragOperation {
            if dropOperation == .on {
                if row >= 0, row < items.count, items[row].isDirectory { return .copy }
                return []
            }
            return .copy
        }

        func tableView(_ tableView: NSTableView, acceptDrop info: NSDraggingInfo, row: Int, dropOperation: NSTableView.DropOperation) -> Bool {
            guard let fileURLs = info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
                  !fileURLs.isEmpty else { return false }

            let targetDir: URL
            if dropOperation == .on, row >= 0, row < items.count, items[row].isDirectory {
                targetDir = items[row].url
            } else {
                targetDir = parent.viewModel.currentPath
            }
            return parent.onDropFiles(fileURLs, parent.viewModel)
        }
    }
}
