import Foundation
import AppKit

enum AppConstants {
    // MARK: - Window
    static let defaultWidth: CGFloat = 1200
    static let defaultHeight: CGFloat = 800
    static let minPaneWidth: CGFloat = 200

    // MARK: - Colors
    static let focusBorderColor = NSColor.systemBlue
    static let focusBorderWidth: CGFloat = 2
    static let unfocusBorderWidth: CGFloat = 1
    static let unfocusBorderColor = NSColor.separatorColor
    static let backgroundColor = NSColor.windowBackgroundColor
    static let rowSelectedBg = NSColor.selectedControlColor
    static let pathBarBg = NSColor.controlBackgroundColor

    // MARK: - Font
    static let fileNameFontSize: CGFloat = 13
    static let detailFontSize: CGFloat = 11
    static let pathBarFontSize: CGFloat = 12

    // MARK: - Quick Access
    static let quickAccessLocations: [(label: String, icon: String, path: String)] = [
        ("主目录", "🏠", "~"),
        ("桌面", "🖥", "~/Desktop"),
        ("下载", "⬇️", "~/Downloads"),
        ("文稿", "📄", "~/Documents"),
        ("iCloud", "☁️", "~/Library/Mobile Documents/com~apple~CloudDocs"),
        ("外接磁盘", "💾", "/Volumes"),
    ]

    // MARK: - Sort
    static let hiddenFilePrefix = "."

    // MARK: - Table Columns
    static let columnName = "名称"
    static let columnSize = "大小"
    static let columnDate = "修改日期"
}
