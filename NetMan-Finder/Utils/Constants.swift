import Foundation
import AppKit
import SwiftUI

// MARK: - 主题

enum AppTheme: String, CaseIterable, Codable {
    case light = "浅色"
    case dark = "深色"
    case ocean = "海洋蓝"
    case forest = "森林绿"
    case purple = "星空紫"
    case pink = "樱花粉"

    var colorScheme: ColorScheme {
        switch self {
        case .light: return .light
        case .dark, .ocean, .forest, .purple, .pink: return .dark
        }
    }

    var focusBorderColor: Color {
        return Color.red
    }

    /// 工具栏/侧边栏预览小圆点颜色
    var swatchColor: Color {
        switch self {
        case .light: return Color(nsColor: .windowBackgroundColor)
        case .dark: return Color(nsColor: .darkGray)
        case .ocean: return Color.blue.opacity(0.6)
        case .forest: return Color.green.opacity(0.5)
        case .purple: return Color.purple.opacity(0.5)
        case .pink: return Color.pink.opacity(0.5)
        }
    }

    /// 背景着色（叠加在系统背景之上）
    var tintOverlay: Color? {
        switch self {
        case .light, .dark: return nil
        case .ocean: return Color.blue.opacity(0.10)
        case .forest: return Color.green.opacity(0.08)
        case .purple: return Color.purple.opacity(0.10)
        case .pink: return Color.pink.opacity(0.10)
        }
    }

    /// 侧边栏/预览面板背景
    var panelBackground: Color {
        switch self {
        case .light, .dark: return Color(nsColor: .controlBackgroundColor)
        case .ocean: return Color.blue.opacity(0.12)
        case .forest: return Color.green.opacity(0.10)
        case .purple: return Color.purple.opacity(0.12)
        case .pink: return Color.pink.opacity(0.12)
        }
    }
}

// MARK: - 常量

enum AppConstants {
    // MARK: - Window
    static let defaultWidth: CGFloat = 1200
    static let defaultHeight: CGFloat = 800
    static let minPaneWidth: CGFloat = 200

    // MARK: - Colors（由主题动态决定，保留默认值供 NSView 使用）
    static let focusBorderWidth: CGFloat = 1.5
    static let unfocusBorderWidth: CGFloat = 0.5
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
