import SwiftUI
import AppKit

/// 支持 firstResponder 的 NSTableView：点击后自动获取焦点，使上下键导航生效
class FocusableTableView: NSTableView {
    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        // 延迟抢焦点，等 SwiftUI 焦点处理完
        DispatchQueue.main.async {
            if let window = self.window, window.firstResponder !== self {
                window.makeFirstResponder(self)
            }
        }
    }
}

struct FileTableView: NSViewRepresentable {
    let items: [FileItem]
    @Binding var selectedIndex: Int?
    @Binding var selectedItem: FileItem?
    let onDoubleClick: (FileItem) -> Void
    let onDropFiles: ([URL], FilePaneViewModel) -> Bool
    let onFocus: () -> Void
    let onNavigateUp: () -> Void
    @ObservedObject var viewModel: FilePaneViewModel
    var sortField: ToolbarView.SortField = .name
    var sortAscending: Bool = true
    var onSortChange: ((ToolbarView.SortField) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder

        let tableView = FocusableTableView()
        tableView.style = .plain
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.dataSource = context.coordinator
        tableView.delegate = context.coordinator
        tableView.doubleAction = #selector(Coordinator.onDoubleClick)
        tableView.target = context.coordinator
        tableView.rowHeight = 24
        tableView.selectionHighlightStyle = .regular
        tableView.allowsMultipleSelection = true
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

        // 更新排序指示器
        updateSortIndicator(tableView)
    }

    private func updateSortIndicator(_ tableView: NSTableView) {
        // 清除所有列的指示器
        for col in tableView.tableColumns {
            tableView.setIndicatorImage(nil, in: col)
        }

        // 设置当前排序列的指示器
        let targetIdentifier: String
        switch sortField {
        case .name: targetIdentifier = "name"
        case .size: targetIdentifier = "size"
        case .date: targetIdentifier = "date"
        case .kind: targetIdentifier = "name" // kind 排序用 name 列
        }

        let image = NSImage(named: sortAscending ? NSImage.Name("NSAscendingSortIndicator") : NSImage.Name("NSDescendingSortIndicator"))
        if image == nil {
            // 自定义箭头
            let arrow = NSTextField(labelWithString: sortAscending ? " ↑" : " ↓")
            arrow.font = NSFont.systemFont(ofSize: 10, weight: .medium)
            arrow.textColor = NSColor.secondaryLabelColor
            arrow.sizeToFit()
        }
        for col in tableView.tableColumns {
            if col.identifier.rawValue == targetIdentifier {
                let indicator: NSImage
                if sortAscending {
                    indicator = NSImage(named: "NSAscendingSortIndicator") ?? NSImage()
                } else {
                    indicator = NSImage(named: "NSDescendingSortIndicator") ?? NSImage()
                }
                tableView.setIndicatorImage(indicator, in: col)
            }
        }
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate {
        var parent: FileTableView
        var items: [FileItem]
        weak var tableView: NSTableView?
        private var copiedURLs: [URL] = []
        private var savedSelectedItems: [FileItem] = []  // 菜单显示时保存的选中项
        private var notificationObserver: NSObjectProtocol?

        init(_ parent: FileTableView) {
            self.parent = parent
            self.items = parent.items
            super.init()
            setupNotificationObservers()
        }

        deinit {
            if let observer = notificationObserver {
                NotificationCenter.default.removeObserver(observer)
            }
        }

        private func setupNotificationObservers() {
            // 只有 selectAll 用通知（需要 NSTableView），copy/paste 由 MainWindowView 处理
            notificationObserver = NotificationCenter.default.addObserver(
                forName: .doSelectAll, object: nil, queue: .main
            ) { [weak self] notification in
                guard let self = self, let tv = self.tableView else { return }
                // 只响应对应 viewModel 的通知
                guard let activeVMId = notification.object as? ObjectIdentifier,
                      activeVMId == ObjectIdentifier(self.parent.viewModel) else { return }
                tv.selectAll(nil)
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
                // 分组分隔线（按类型排序时，不同类型之间显示）
                if needsGroupSeparator(before: row) {
                    let sep = NSView()
                    sep.translatesAutoresizingMaskIntoConstraints = false
                    sep.wantsLayer = true
                    sep.layer?.backgroundColor = NSColor.separatorColor.cgColor
                    cell.addSubview(sep)
                    NSLayoutConstraint.activate([
                        sep.topAnchor.constraint(equalTo: cell.topAnchor),
                        sep.leadingAnchor.constraint(equalTo: cell.leadingAnchor),
                        sep.trailingAnchor.constraint(equalTo: cell.trailingAnchor),
                        sep.heightAnchor.constraint(equalToConstant: 1),
                    ])

                    // 分组标题
                    let headerLabel = NSTextField(labelWithString: typeCategory(item))
                    headerLabel.translatesAutoresizingMaskIntoConstraints = false
                    headerLabel.font = NSFont.systemFont(ofSize: 10, weight: .semibold)
                    headerLabel.textColor = NSColor.secondaryLabelColor
                    cell.addSubview(headerLabel)
                    NSLayoutConstraint.activate([
                        headerLabel.topAnchor.constraint(equalTo: sep.bottomAnchor, constant: 2),
                        headerLabel.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6),
                    ])
                }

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

                // 如果有分隔线，图标和名称往下移
                let hasSep = needsGroupSeparator(before: row)
                let topOffset: CGFloat = hasSep ? 16 : 0
                let rowH: CGFloat = hasSep ? 40 : 24

                NSLayoutConstraint.activate([
                    iconView.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6),
                    iconView.centerYAnchor.constraint(equalTo: cell.centerYAnchor, constant: topOffset / 2),
                    iconView.widthAnchor.constraint(equalToConstant: 18),
                    iconView.heightAnchor.constraint(equalToConstant: 18),
                    label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6),
                    label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6),
                    label.centerYAnchor.constraint(equalTo: cell.centerYAnchor, constant: topOffset / 2),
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

        func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
            if needsGroupSeparator(before: row) { return 40 }
            return 24
        }

        // MARK: Column Header Click

        func tableView(_ tableView: NSTableView, mouseDownInHeaderOf tableColumn: NSTableColumn) {
            let colId = tableColumn.identifier.rawValue
            let field: ToolbarView.SortField
            switch colId {
            case "name": field = .name
            case "size": field = .size
            case "date": field = .date
            default: return
            }
            parent.onSortChange?(field)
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

        // MARK: Context Menu

        func buildContextMenu() -> NSMenu {
            let menu = NSMenu()
            menu.delegate = self

            let menuItems: [(String, Selector, String)] = [
                ("打开", #selector(contextOpen), ""),
                ("移至废纸篓", #selector(contextTrash), ""),
                ("---", #selector(doNothing), ""),
                ("隔空投送…", #selector(contextAirDrop), ""),
                ("---", #selector(doNothing), ""),
                ("拷贝", #selector(contextCopy), "c"),
                ("粘贴", #selector(contextPaste), "v"),
                ("复制路径", #selector(contextCopyPath), ""),
                ("---", #selector(doNothing), ""),
                ("新建文件夹", #selector(contextNewFolder), ""),
                ("重命名", #selector(contextRename), ""),
                ("批量重命名…", #selector(contextBatchRename), ""),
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

            // 只在右键点击的行不在当前选中范围内时才改变选中
            if row >= 0, row < items.count, !tableView.selectedRowIndexes.contains(row) {
                tableView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
            }

            // 保存当前所有选中项（菜单操作时使用，避免菜单关闭后选中状态变化）
            savedSelectedItems = tableView.selectedRowIndexes.sorted().compactMap { $0 < items.count ? items[$0] : nil }

            // 更新选中状态
            let selectedRows = tableView.selectedRowIndexes
            if let first = selectedRows.sorted().first, first < items.count {
                parent.selectedIndex = first
                parent.selectedItem = items[first]
            }

            // 动态更新"打开方式"子菜单
            // 先移除旧的（tag=999 的项和它前面的分隔线）
            if let oldIndex = menu.items.firstIndex(where: { $0.tag == 999 }) {
                // 移除前面的分隔线
                if oldIndex > 0, menu.items[oldIndex - 1].isSeparatorItem {
                    menu.removeItem(at: oldIndex - 1)
                }
                menu.removeItem(at: menu.items.firstIndex(where: { $0.tag == 999 }) ?? 0)
            }

            // 如果选中的是文件（非文件夹），插入"打开方式"
            if let item = parent.selectedItem, !item.isDirectory {
                let openWithItem = NSMenuItem(title: "打开方式", action: nil, keyEquivalent: "")
                openWithItem.tag = 999
                openWithItem.submenu = buildOpenWithMenu(for: item.url)

                // 插入到"打开"(index 0) 之后
                menu.insertItem(NSMenuItem.separator(), at: 1)
                menu.insertItem(openWithItem, at: 2)
            }

            // 动态插入/移除"浏览压缩包"菜单项
            if let oldArchiveIndex = menu.items.firstIndex(where: { $0.tag == 998 }) {
                menu.removeItem(at: oldArchiveIndex)
            }
            if let item = parent.selectedItem, !item.isDirectory, ArchiveService.isArchive(item.url) {
                let archiveItem = NSMenuItem(title: "浏览压缩包", action: #selector(contextBrowseArchive), keyEquivalent: "")
                archiveItem.tag = 998
                archiveItem.target = self
                // 插入到"打开"之后（考虑"打开方式"可能已插入的情况）
                let insertIndex = menu.items.firstIndex(where: { $0.tag == 999 }) ?? 0
                menu.insertItem(archiveItem, at: insertIndex + 1)
            }
        }

        // MARK: - 打开方式

        private func buildOpenWithMenu(for url: URL) -> NSMenu {
            let submenu = NSMenu()

            // 获取所有能打开此文件的应用
            let appURLs = NSWorkspace.shared.urlsForApplications(toOpen: url)
            let defaultApp = NSWorkspace.shared.urlForApplication(toOpen: url)

            // 默认应用放最前面
            var seen = Set<String>()
            if let defaultApp = defaultApp {
                addAppItem(to: submenu, appURL: defaultApp, fileURL: url, isDefault: true)
                seen.insert(defaultApp.path)
                submenu.addItem(NSMenuItem.separator())
            }

            // 其他应用按名称排序
            let sortedApps = appURLs.filter { !seen.contains($0.path) }
                .sorted { getAppName($0).localizedStandardCompare(getAppName($1)) == .orderedAscending }

            for appURL in sortedApps {
                addAppItem(to: submenu, appURL: appURL, fileURL: url, isDefault: false)
            }

            if appURLs.isEmpty && defaultApp == nil {
                let item = NSMenuItem(title: "无可用应用", action: nil, keyEquivalent: "")
                item.isEnabled = false
                submenu.addItem(item)
            }

            return submenu
        }

        private func addAppItem(to menu: NSMenu, appURL: URL, fileURL: URL, isDefault: Bool) {
            let appName = getAppName(appURL)
            let title = isDefault ? "\(appName) (默认)" : appName

            let menuItem = NSMenuItem(title: title, action: #selector(contextOpenWith), keyEquivalent: "")
            menuItem.target = self
            menuItem.representedObject = ["appURL": appURL, "fileURL": fileURL]

            // 获取应用图标
            let icon = NSWorkspace.shared.icon(forFile: appURL.path)
            icon.size = NSSize(width: 16, height: 16)
            menuItem.image = icon

            menu.addItem(menuItem)
        }

        private func getAppName(_ url: URL) -> String {
            // /Applications/Xcode.app/Contents/MacOS/Xcode → Xcode
            var name = url.deletingPathExtension().lastPathComponent
            if name.isEmpty { name = url.lastPathComponent }
            return name
        }

        @objc private func contextOpenWith(_ sender: NSMenuItem) {
            guard let dict = sender.representedObject as? [String: URL],
                  let appURL = dict["appURL"],
                  let fileURL = dict["fileURL"] else { return }

            NSWorkspace.shared.open([fileURL], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration())
        }

        @objc private func contextOpen() {
            guard let item = parent.selectedItem else { return }
            parent.onDoubleClick(item)
        }

        @objc private func contextBrowseArchive() {
            guard let item = parent.selectedItem else { return }
            Task { @MainActor in
                await parent.viewModel.browseArchive(item)
            }
        }

        @objc private func contextAirDrop() {
            guard let tableView = tableView else { return }
            let selectedRows = tableView.selectedRowIndexes
            let urls = selectedRows.sorted().compactMap { $0 < items.count ? items[$0].url : nil }
            guard !urls.isEmpty else { return }

            let contentView = tableView.superview?.superview ?? tableView
            let picker = NSSharingServicePicker(items: urls)
            picker.show(relativeTo: contentView.bounds, of: contentView, preferredEdge: .minY)
        }

        @objc func contextCopy() {
            guard let tableView = tableView else { return }
            let selectedRows = tableView.selectedRowIndexes
            var urls: [URL] = []
            if selectedRows.count > 1 {
                urls = selectedRows.sorted().compactMap { $0 < items.count ? items[$0].url : nil }
            } else if let item = parent.selectedItem {
                urls = [item.url]
            }
            guard !urls.isEmpty else { return }

            let pb = NSPasteboard.general
            pb.clearContents()
            for url in urls {
                pb.setData(url.dataRepresentation, forType: .fileURL)
            }
            if let first = urls.first {
                pb.setString(first.path, forType: .string)
            }
            copiedURLs = urls
        }

        @objc func contextPaste() {
            // 优先从本地 copiedURLs 读取，否则从系统剪贴板读取
            var urls = copiedURLs
            if urls.isEmpty {
                if let fileURLs = NSPasteboard.general.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] {
                    urls = fileURLs
                }
            }
            guard !urls.isEmpty else { return }

            let vm = parent.viewModel
            Task { @MainActor in
                let destDir = MainActor.assumeIsolated { vm.currentPath }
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
            // 优先用菜单显示时保存的选中项，避免菜单关闭后选中状态丢失
            let selectedItems: [FileItem]
            if savedSelectedItems.count > 1 {
                selectedItems = savedSelectedItems
            } else if let item = parent.selectedItem {
                selectedItems = [item]
            } else {
                return
            }
            Task { @MainActor in
                await self.parent.viewModel.deleteItems(selectedItems)
                if let error = self.parent.viewModel.errorMessage {
                    self.parent.viewModel.errorMessage = nil

                    let alert = NSAlert()
                    alert.messageText = "无法移至废纸篓"
                    alert.informativeText = error + "\n\n是否永久删除这些文件？"
                    alert.addButton(withTitle: "永久删除")
                    alert.addButton(withTitle: "取消")
                    alert.alertStyle = .warning

                    guard let window = NSApp.keyWindow else { return }
                    alert.beginSheetModal(for: window) { response in
                        if response == .alertFirstButtonReturn {
                            Task { @MainActor in
                                for item in selectedItems {
                                    try? await FileService.deleteItemPermanently(at: item.url)
                                }
                                self.parent.viewModel.loadDirectory()
                            }
                        }
                    }
                }
            }
        }

        // MARK: - 批量重命名

        @objc private func contextBatchRename() {
            guard let tableView = tableView else { return }
            let selectedItems: [FileItem]
            if tableView.selectedRowIndexes.count > 1 {
                selectedItems = tableView.selectedRowIndexes.sorted().map { items[$0] }
            } else if let item = parent.selectedItem {
                selectedItems = [item]
            } else {
                return
            }

            let vm = parent.viewModel
            let directory = MainActor.assumeIsolated { vm.currentPath }

            // 创建托管窗口来显示 Sheet
            guard let window = NSApp.keyWindow else { return }

            let hostingView = NSHostingView(rootView: BatchRenameView(
                items: selectedItems,
                directory: directory,
                onRename: { renames in
                    Task { @MainActor in
                        await vm.batchRename(renames)
                    }
                }
            ))

            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 560, height: 480),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            panel.title = "批量重命名"
            panel.contentView = hostingView
            panel.center()
            panel.makeKeyAndOrderFront(nil)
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

        // MARK: - 分组分隔线

        private func needsGroupSeparator(before row: Int) -> Bool {
            guard parent.sortField == .kind, row > 0, row < items.count else { return false }
            return typeCategory(items[row]) != typeCategory(items[row - 1])
        }

        private func typeCategory(_ item: FileItem) -> String {
            if item.isDirectory { return "文件夹" }
            let ext = item.url.pathExtension.lowercased()
            let imageExts: Set<String> = ["jpg", "jpeg", "png", "gif", "bmp", "tiff", "tif", "heic", "webp", "svg", "ico"]
            let videoExts: Set<String> = ["mp4", "mov", "avi", "mkv", "wmv", "flv", "webm", "m4v", "3gp"]
            let audioExts: Set<String> = ["mp3", "m4a", "wav", "aac", "flac", "ogg", "wma", "aiff"]
            let docExts: Set<String> = ["pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "md", "rtf", "csv"]
            let codeExts: Set<String> = ["swift", "py", "js", "ts", "java", "c", "cpp", "h", "hpp", "html", "css", "json", "xml", "yaml", "yml", "sh", "bash", "go", "rs", "rb", "php", "sql", "vue", "jsx", "tsx"]
            let archiveExts: Set<String> = ["zip", "rar", "7z", "tar", "gz", "dmg", "pkg"]
            let appExts: Set<String> = ["app", "exe"]

            if imageExts.contains(ext) { return "图片" }
            if videoExts.contains(ext) { return "视频" }
            if audioExts.contains(ext) { return "音频" }
            if docExts.contains(ext) { return "文档" }
            if codeExts.contains(ext) { return "代码" }
            if archiveExts.contains(ext) { return "压缩包" }
            if appExts.contains(ext) { return "应用程序" }
            if ext.isEmpty { return "文件" }
            return ".\(ext) 文件"
        }
    }
}
