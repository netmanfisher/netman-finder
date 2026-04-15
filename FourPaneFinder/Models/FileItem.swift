import Foundation
import AppKit

/// 文件/文件夹数据模型
struct FileItem: Identifiable, Hashable {
    let id: String
    let url: URL
    let name: String
    let isDirectory: Bool
    let fileSize: Int64?
    let modificationDate: Date?
    let icon: NSImage

    init(url: URL) {
        self.id = url.path
        self.url = url.resolvingSymlinksInPath()
        self.name = url.lastPathComponent

        let keys: Set<URLResourceKey> = [
            .isDirectoryKey,
            .fileSizeKey,
            .contentModificationDateKey,
        ]

        let rv = try? url.resourceValues(forKeys: keys)
        self.isDirectory = rv?.isDirectory ?? false
        self.fileSize = rv?.fileSize.map { Int64($0) }
        self.modificationDate = rv?.contentModificationDate

        let img = NSWorkspace.shared.icon(forFile: self.url.path)
        img.size = NSSize(width: 20, height: 20)
        self.icon = img
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: FileItem, rhs: FileItem) -> Bool { lhs.id == rhs.id }

    var displaySize: String {
        guard let size = fileSize, !isDirectory else { return "--" }
        return Int64(size).fileSizeString
    }

    var displayDate: String {
        guard let date = modificationDate else { return "--" }
        return date.shortDateString
    }
}
