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

    private var fileSystemSource: DispatchSourceFileSystemObject?
    private var monitoredFD: Int32 = -1

    init(initialPath: URL = URL.userHome) {
        self.currentPath = initialPath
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

        Task {
            let loadedItems = await Task.detached {
                Self.loadItems(targetURL)
            }.value

            self.currentPath = targetURL
            self.items = loadedItems
            self.isLoading = false
            self.errorMessage = nil
            self.startMonitoring(targetURL)
        }
    }

    private nonisolated static func loadItems(_ url: URL) -> [FileItem] {
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey],
            options: .skipsSubdirectoryDescendants
        ) else { return [] }

        let visible = contents.filter { !$0.lastPathComponent.hasPrefix(".") }
        let fileItems = visible.map { FileItem(url: $0) }

        return fileItems.sorted { a, b in
            if a.isDirectory != b.isDirectory { return a.isDirectory }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }

    func navigateInto(_ item: FileItem) {
        guard item.isDirectory else { return }
        loadDirectory(item.url)
    }

    func navigateUp() {
        let parent = currentPath.deletingLastPathComponent()
        if parent.path != currentPath.path { loadDirectory(parent) }
    }

    func navigateToPath(_ path: String) {
        let expanded = path.replacingOccurrences(of: "~", with: URL.userHome.path)
        loadDirectory(URL(fileURLWithPath: expanded))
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
        let newItems = Self.loadItems(url)
        if items.map(\.id) != newItems.map(\.id) {
            items = newItems
        }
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
}
