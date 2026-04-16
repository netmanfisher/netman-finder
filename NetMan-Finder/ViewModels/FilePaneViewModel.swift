import Foundation
import Combine
import AppKit

@MainActor
class FilePaneViewModel: ObservableObject {
    @Published var currentPath: URL
    @Published var items: [FileItem] = []
    @Published var selectedItem: FileItem?
    @Published var selectedIndex: Int?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showHidden: Bool = false
    @Published var viewMode: ToolbarView.ViewMode = .list
    @Published var sortField: ToolbarView.SortField = .kind
    @Published var sortAscending: Bool = true

    // 搜索/过滤
    @Published var searchQuery: String = ""

    // 压缩包浏览状态
    @Published var isBrowsingArchive: Bool = false
    @Published var archiveName: String = ""
    private var archiveOriginalPath: URL?

    private var fileSystemSource: DispatchSourceFileSystemObject?
    private var monitoredFD: Int32 = -1

    init(initialPath: URL = URL.userHome) {
        self.currentPath = initialPath
    }

    /// 应用搜索过滤后的结果
    var displayedItems: [FileItem] {
        guard !searchQuery.isEmpty else { return items }
        let query = searchQuery.lowercased()
        return items.filter { $0.name.lowercased().contains(query) }
    }

    func loadDirectory(_ url: URL? = nil) {
        let targetURL = url ?? currentPath
        guard FileManager.default.fileExists(atPath: targetURL.path) else {
            errorMessage = "路径不存在: \(targetURL.path)"
            return
        }

        isLoading = true
        selectedItem = nil
        selectedIndex = nil

        let shouldShowHidden = showHidden
        Task {
            let loadedItems = await Task.detached {
                Self.loadItems(targetURL, showHidden: shouldShowHidden)
            }.value

            self.currentPath = targetURL
            self.items = loadedItems
            self.isLoading = false
            self.errorMessage = nil
            self.startMonitoring(targetURL)
        }
    }

    private nonisolated static func loadItems(_ url: URL, showHidden: Bool) -> [FileItem] {
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey],
            options: .skipsSubdirectoryDescendants
        ) else { return [] }

        let filtered = showHidden ? contents : contents.filter { !$0.lastPathComponent.hasPrefix(".") }
        let fileItems = filtered.map { FileItem(url: $0) }

        return fileItems.sorted { a, b in
            if a.isDirectory != b.isDirectory { return a.isDirectory }
            return a.url.pathExtension.localizedStandardCompare(b.url.pathExtension) == .orderedAscending
        }
    }

    func navigateInto(_ item: FileItem) {
        guard item.isDirectory else { return }
        loadDirectory(item.url)
    }

    func navigateUp() {
        // 如果正在浏览压缩包，退出回到原始目录
        if isBrowsingArchive, let original = archiveOriginalPath {
            isBrowsingArchive = false
            archiveName = ""
            archiveOriginalPath = nil
            loadDirectory(original)
            return
        }
        let parent = currentPath.deletingLastPathComponent()
        if parent.path != currentPath.path { loadDirectory(parent) }
    }

    func navigateToPath(_ path: String) {
        let expanded = path.replacingOccurrences(of: "~", with: URL.userHome.path)
        // 如果正在浏览压缩包，先退出
        if isBrowsingArchive {
            isBrowsingArchive = false
            archiveName = ""
            archiveOriginalPath = nil
        }
        loadDirectory(URL(fileURLWithPath: expanded))
    }

    /// 进入压缩包浏览模式
    func browseArchive(_ item: FileItem) async {
        isLoading = true
        do {
            let extractedURL = try await ArchiveService.extract(archive: item.url)
            isBrowsingArchive = true
            archiveName = item.name
            archiveOriginalPath = currentPath
            loadDirectory(extractedURL)
        } catch {
            isLoading = false
            errorMessage = "解压失败: \(error.localizedDescription)"
        }
    }

    // MARK: - File System Monitoring

    private func startMonitoring(_ url: URL) {
        if let src = fileSystemSource { src.cancel(); fileSystemSource = nil }
        if monitoredFD >= 0 { close(monitoredFD); monitoredFD = -1 }

        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        monitoredFD = fd

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename, .revoke],
            queue: DispatchQueue.global(qos: .utility)
        )

        let currentPath = url.path
        source.setEventHandler { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self?.reloadIfNeeded(path: currentPath)
            }
        }

        source.setCancelHandler { [weak self] in
            guard let self = self else { return }
            if self.monitoredFD >= 0 { close(self.monitoredFD); self.monitoredFD = -1 }
        }

        fileSystemSource = source
        source.resume()
    }

    private func reloadIfNeeded(path: String) {
        let url = URL(fileURLWithPath: path)
        let newItems = Self.loadItems(url, showHidden: showHidden)
        if items.map(\.id) != newItems.map(\.id) {
            items = newItems
        }
    }

    // MARK: - Sorting

    func sortItems(by field: ToolbarView.SortField, ascending: Bool) {
        items.sort { a, b in
            // 文件夹始终在前
            if a.isDirectory != b.isDirectory { return a.isDirectory }

            let result: Bool
            switch field {
            case .name:
                result = a.name.localizedStandardCompare(b.name) == .orderedAscending
            case .size:
                result = (a.fileSize ?? 0) < (b.fileSize ?? 0)
            case .date:
                result = (a.modificationDate ?? .distantPast) < (b.modificationDate ?? .distantPast)
            case .kind:
                result = a.url.pathExtension.localizedStandardCompare(b.url.pathExtension) == .orderedAscending
            }
            return ascending ? result : !result
        }
    }

    func toggleSort(field: ToolbarView.SortField) {
        if sortField == field {
            sortAscending.toggle()
        } else {
            sortField = field
            sortAscending = true
        }
        sortItems(by: sortField, ascending: sortAscending)
    }

    // MARK: - File Operations

    func deleteSelectedItem() async {
        guard let item = selectedItem else { return }
        do {
            _ = try await FileService.trashItem(at: item.url)
            loadDirectory()
        } catch let error as FileServiceError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = "删除失败: \(error.localizedDescription)"
        }
    }

    func deleteItems(_ fileItems: [FileItem]) async {
        var errors: [String] = []
        for item in fileItems {
            do {
                _ = try await FileService.trashItem(at: item.url)
            } catch {
                errors.append("\(item.name): \(error.localizedDescription)")
            }
        }
        if !errors.isEmpty {
            errorMessage = "部分文件删除失败:\n" + errors.joined(separator: "\n")
        }
        loadDirectory()
    }

    func permanentDeleteSelectedItem() async {
        guard let item = selectedItem else { return }
        do {
            try await FileService.deleteItemPermanently(at: item.url)
            loadDirectory()
        } catch {
            errorMessage = "永久删除失败: \(error.localizedDescription)"
        }
    }

    func createFolder(name: String) async {
        do {
            _ = try await FileService.createFolder(in: currentPath, name: name)
            loadDirectory()
        } catch {
            errorMessage = "创建文件夹失败: \(error.localizedDescription)"
        }
    }

    func renameSelectedItem(to newName: String) async {
        guard let item = selectedItem else { return }
        do {
            let newURL = try await FileService.renameItem(at: item.url, to: newName)
            loadDirectory()
            if let idx = items.firstIndex(where: { $0.id == newURL.path }) {
                selectedIndex = idx
                selectedItem = items[idx]
            }
        } catch {
            errorMessage = "重命名失败: \(error.localizedDescription)"
        }
    }

    func copySelectedItemPath() {
        guard let item = selectedItem else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(item.url.path, forType: .string)
    }

    // MARK: - Quick Look

    func quickLookSelected() {
        guard let item = selectedItem else { return }
        QuickLookWindow.show(item: item, items: items)
    }

    // MARK: - Batch Rename

    func batchRename(_ renames: [FileItem: String]) async {
        var errors: [String] = []
        for (item, newName) in renames {
            guard newName != item.name, !newName.isEmpty else { continue }
            do {
                _ = try await FileService.renameItem(at: item.url, to: newName)
            } catch {
                errors.append("\(item.name) → \(newName): \(error.localizedDescription)")
            }
        }
        if !errors.isEmpty {
            errorMessage = "批量重命名部分失败:\n" + errors.joined(separator: "\n")
        }
        loadDirectory()
    }
}
