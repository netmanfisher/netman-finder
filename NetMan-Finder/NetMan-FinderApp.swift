import SwiftUI

@main
struct NetMan_FinderApp: App {
    init() {
        // 全局键盘监听：空格预览、Backspace 返回上级
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // 如果 QuickLook 窗口正在显示，不拦截（让 QuickLook 自己处理）
            if let keyWindow = NSApp.keyWindow, keyWindow is QuickLookWindow {
                return event
            }
            // 如果正在编辑文本框，不拦截
            if NSApp.keyWindow?.firstResponder is NSText {
                return event
            }

            switch event.keyCode {
            case 49: // Space → Quick Look 预览
                NotificationCenter.default.post(name: .quickLookSelected, object: nil)
                return nil
            case 51: // Backspace → 返回上级
                NotificationCenter.default.post(name: .navigateUp, object: nil)
                return nil
            case 125: // Down → 选择下一个文件
                NotificationCenter.default.post(name: .selectNextFile, object: nil)
                return nil
            case 126: // Up → 选择上一个文件
                NotificationCenter.default.post(name: .selectPreviousFile, object: nil)
                return nil
            default:
                break
            }
            return event
        }
    }

    var body: some Scene {
        WindowGroup {
            MainWindowView()
                .onAppear {
                    // 自动保存窗口位置和大小
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        if let window = NSApp.windows.first(where: { $0.isVisible && $0.title != "" }) {
                            window.setFrameAutosaveName("NetManFinderMainWindow")
                        }
                    }
                }
        }
        .windowStyle(.titleBar)
        .defaultSize(width: AppConstants.defaultWidth, height: AppConstants.defaultHeight)
        .windowToolbarStyle(.unified(showsTitle: true))
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新建文件夹") {
                    NotificationCenter.default.post(name: .createFolder, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("新建标签页") {
                    NotificationCenter.default.post(name: .newTab, object: nil)
                }
                .keyboardShortcut("t", modifiers: .command)
            }
            CommandGroup(after: .newItem) {
                Button("关闭标签页") {
                    NotificationCenter.default.post(name: .closeTab, object: nil)
                }
                .keyboardShortcut("w", modifiers: .command)

                Button("显示隐藏文件") {
                    NotificationCenter.default.post(name: .toggleHiddenFiles, object: nil)
                }
                .keyboardShortcut(".", modifiers: [.command, .shift])
            }
            CommandMenu("编辑") {
                Button("全选") {
                    NotificationCenter.default.post(name: .doSelectAll, object: nil)
                }
                .keyboardShortcut("a", modifiers: .command)

                Button("拷贝") {
                    NotificationCenter.default.post(name: .doCopy, object: nil)
                }
                .keyboardShortcut("c", modifiers: .command)

                Button("粘贴") {
                    NotificationCenter.default.post(name: .doPaste, object: nil)
                }
                .keyboardShortcut("v", modifiers: .command)
            }
        }
    }
}

extension Notification.Name {
    static let quickLookSelected = Notification.Name("quickLookSelected")
    static let navigateUp = Notification.Name("navigateUp")
    static let createFolder = Notification.Name("createFolder")
    static let toggleHiddenFiles = Notification.Name("toggleHiddenFiles")
    static let previewNavigateNext = Notification.Name("previewNavigateNext")
    static let previewNavigatePrevious = Notification.Name("previewNavigatePrevious")
    static let newTab = Notification.Name("newTab")
    static let closeTab = Notification.Name("closeTab")
    static let selectAllFiles = Notification.Name("selectAllFiles")
    static let doSelectAll = Notification.Name("doSelectAll")
    static let doCopy = Notification.Name("doCopy")
    static let doPaste = Notification.Name("doPaste")
    static let selectNextFile = Notification.Name("selectNextFile")
    static let selectPreviousFile = Notification.Name("selectPreviousFile")
}
