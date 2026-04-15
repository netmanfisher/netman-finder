import Foundation
import AppKit

// MARK: - URL Extensions

extension URL {
    var isDirectory: Bool {
        (try? resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    var fileSize: Int64? {
        (try? resourceValues(forKeys: [.fileSizeKey]))?.fileSize.map { Int64($0) }
    }

    var contentModificationDate: Date? {
        (try? resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    var isHidden: Bool {
        (try? resourceValues(forKeys: [.isHiddenKey]))?.isHidden == true
    }

    var parentDirectory: URL {
        deletingLastPathComponent()
    }

    static var userHome: URL {
        FileManager.default.homeDirectoryForCurrentUser
    }

    func resolved() -> URL {
        (try? resolvingSymlinksInPath()) ?? self
    }
}

// MARK: - String Formatting

extension Int64 {
    var fileSizeString: String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: self)
    }
}

extension Date {
    var shortDateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: self)
    }
}
