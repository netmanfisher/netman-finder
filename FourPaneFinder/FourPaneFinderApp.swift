import SwiftUI

@main
struct FourPaneFinderApp: App {
    var body: some Scene {
        WindowGroup {
            MainWindowView()
        }
        .windowStyle(.titleBar)
        .defaultSize(width: AppConstants.defaultWidth, height: AppConstants.defaultHeight)
        .windowToolbarStyle(.unified(showsTitle: true))
        .commands {
            // 替换 File 菜单部分，添加自定义快捷键
            CommandGroup(replacing: .newItem) {
                Button("新建文件夹") {
                    // 发送通知，由当前活跃窗格处理
                    NotificationCenter.default.post(name: .createFolder, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)
            }

            CommandGroup(after: .newItem) {
                Button("显示隐藏文件") {
                    NotificationCenter.default.post(name: .toggleHiddenFiles, object: nil)
                }
                .keyboardShortcut(".", modifiers: [.command, .shift])
            }
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let createFolder = Notification.Name("createFolder")
    static let toggleHiddenFiles = Notification.Name("toggleHiddenFiles")
}
