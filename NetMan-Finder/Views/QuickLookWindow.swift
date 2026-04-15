import SwiftUI
import AppKit
import AVKit
import AVFoundation

/// 自定义快速预览窗口，支持文本选择/复制、上下键切换文件
class QuickLookWindow: NSWindow {
    private var currentItem: FileItem?
    private var keyMonitor: Any?
    private var player: AVPlayer?

    // 导航相关
    private var allItems: [FileItem] = []
    private var currentIdx: Int = 0

    /// 外部设置此回调以同步选中状态
    static var onNavigate: ((FileItem) -> Void)?

    static private var shared: QuickLookWindow?

    static func show(item: FileItem, items: [FileItem] = []) {
        // 如果已有窗口且是同一文件，关闭它（toggle 行为）
        if let existing = shared, existing.isVisible, existing.currentItem?.id == item.id {
            existing.close()
            shared = nil
            return
        }
        // 如果已有窗口，更新内容而不是关闭重开
        if let existing = shared, existing.isVisible {
            existing.allItems = items
            existing.currentIdx = items.firstIndex(where: { $0.id == item.id }) ?? 0
            existing.update(with: item)
            return
        }

        let window = QuickLookWindow(item: item, items: items)
        shared = window
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    static func closeIfNeeded() {
        if let existing = shared, existing.isVisible {
            existing.close()
            shared = nil
        }
    }

    init(item: FileItem, items: [FileItem] = []) {
        self.currentItem = item
        self.allItems = items
        self.currentIdx = items.firstIndex(where: { $0.id == item.id }) ?? 0

        let screenRect = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        let windowRect = NSRect(
            x: screenRect.midX - 450,
            y: screenRect.midY - 350,
            width: 900,
            height: 700
        )

        super.init(
            contentRect: windowRect,
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )

        title = item.name
        isReleasedWhenClosed = false
        level = .floating
        minSize = NSSize(width: 400, height: 300)

        let container = NSView(frame: NSRect(origin: .zero, size: windowRect.size))
        setupContent(item, in: container)
        self.contentView = container
        setupKeyMonitor()
    }

    deinit {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    override func close() {
        player?.pause()
        player = nil
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        super.close()
    }

    // MARK: - 导航（上下键）

    private func navigateNext() {
        guard currentIdx + 1 < allItems.count else { return }
        currentIdx += 1
        let item = allItems[currentIdx]
        update(with: item)
        QuickLookWindow.onNavigate?(item)
    }

    private func navigatePrevious() {
        guard currentIdx > 0 else { return }
        currentIdx -= 1
        let item = allItems[currentIdx]
        update(with: item)
        QuickLookWindow.onNavigate?(item)
    }

    // MARK: - 更新预览内容

    func update(with item: FileItem) {
        guard currentItem?.id != item.id else { return }
        player?.pause()
        player = nil
        currentItem = item
        title = item.name

        // 清空旧内容，重建
        guard let container = contentView else { return }
        container.subviews.forEach { $0.removeFromSuperview() }
        setupContent(item, in: container)
    }

    // MARK: - 内容构建

    private func setupContent(_ item: FileItem, in container: NSView) {
        if isImageFile(item) {
            setupImagePreview(item, in: container)
        } else if isMediaFile(item) {
            setupMediaPreview(item, in: container)
        } else if let content = loadTextContent(item), !content.isEmpty {
            setupTextPreview(content, in: container)
        } else {
            setupIconPreview(item, in: container)
        }
    }

    // MARK: - Image Preview

    private func setupImagePreview(_ item: FileItem, in container: NSView) {
        guard let image = NSImage(contentsOf: item.url) else {
            setupIconPreview(item, in: container)
            return
        }

        let imageView = NSImageView()
        imageView.image = image
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.frame = container.bounds
        imageView.autoresizingMask = [.width, .height]
        container.addSubview(imageView)
    }

    // MARK: - Text Preview

    private func setupTextPreview(_ content: String, in container: NSView) {
        let scrollView = NSScrollView()
        scrollView.frame = container.bounds
        scrollView.autoresizingMask = [.width, .height]
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder

        let textView = NSTextView()
        textView.string = content
        textView.isEditable = false
        textView.isSelectable = true
        textView.backgroundColor = NSColor.textBackgroundColor
        textView.font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.textColor = NSColor.textColor
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.textContainerInset = NSSize(width: 20, height: 16)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true
        textView.sizeToFit()
        textView.translatesAutoresizingMaskIntoConstraints = false

        scrollView.documentView = textView
        container.addSubview(scrollView)
    }

    // MARK: - Media Preview

    private func setupMediaPreview(_ item: FileItem, in container: NSView) {
        let p = AVPlayer(url: item.url)
        self.player = p
        let playerView = AVPlayerView()
        playerView.player = p
        playerView.controlsStyle = .inline
        playerView.frame = container.bounds
        playerView.autoresizingMask = [.width, .height]
        container.addSubview(playerView)
        p.play()
    }

    // MARK: - Icon Preview

    private func setupIconPreview(_ item: FileItem, in container: NSView) {
        let icon = NSWorkspace.shared.icon(forFile: item.url.path)
        icon.size = NSSize(width: 128, height: 128)

        let imageView = NSImageView()
        imageView.image = icon
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.frame = container.bounds
        imageView.autoresizingMask = [.width, .height]
        container.addSubview(imageView)
    }

    // MARK: - Key Monitor（Space/ESC 关闭，↑↓ 切换文件）

    private func setupKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self, self.isVisible else { return event }

            switch event.keyCode {
            case 53: // Escape → 关闭
                self.close()
                QuickLookWindow.shared = nil
                return nil
            case 49: // Space → 关闭
                self.close()
                QuickLookWindow.shared = nil
                return nil
            case 125: // ↓ → 下一个文件
                self.navigateNext()
                return nil
            case 126: // ↑ → 上一个文件
                self.navigatePrevious()
                return nil
            default:
                break
            }
            return event
        }
    }

    // MARK: - Helpers

    private func isImageFile(_ item: FileItem) -> Bool {
        let exts: Set<String> = ["jpg", "jpeg", "png", "gif", "bmp", "tiff", "tif", "heic", "webp", "svg", "ico"]
        return exts.contains(item.url.pathExtension.lowercased())
    }

    private func isMediaFile(_ item: FileItem) -> Bool {
        let exts: Set<String> = [
            "mp4", "mov", "avi", "mkv", "wmv", "flv", "webm", "m4v", "3gp",
            "mp3", "m4a", "wav", "aac", "flac", "ogg", "wma", "aiff",
        ]
        return exts.contains(item.url.pathExtension.lowercased())
    }

    private func loadTextContent(_ item: FileItem) -> String? {
        guard let data = try? Data(contentsOf: item.url),
              let content = String(data: data, encoding: .utf8) else {
            return nil
        }
        let maxChars = 100000
        if content.count > maxChars {
            return String(content.prefix(maxChars)) + "\n\n... (文件过长，仅显示前部分)"
        }
        return content
    }
}
