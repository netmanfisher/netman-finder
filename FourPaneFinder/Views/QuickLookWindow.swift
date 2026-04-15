import SwiftUI
import AppKit
import AVKit
import AVFoundation

/// 自定义快速预览窗口，支持文本选择和复制
class QuickLookWindow: NSWindow {
    private var item: FileItem?
    private var keyMonitor: Any?

    static private var shared: QuickLookWindow?

    static func show(item: FileItem) {
        // 如果已有窗口且是同一文件，关闭它
        if let existing = shared, existing.isVisible, existing.item?.id == item.id {
            existing.close()
            shared = nil
            return
        }
        // 如果已有窗口，先关闭
        shared?.close()

        let window = QuickLookWindow(item: item)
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

    init(item: FileItem) {
        self.item = item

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

        if isImageFile(item) {
            setupImagePreview(item, in: container)
        } else if isMediaFile(item) {
            setupMediaPreview(item, in: container)
        } else if let content = loadTextContent(item), !content.isEmpty {
            setupTextPreview(content, in: container)
        } else {
            setupIconPreview(item, in: container)
        }

        self.contentView = container
        setupKeyMonitor()
    }

    deinit {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    override func close() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        super.close()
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

        // 设置 textView 宽度跟随 scrollView
        textView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = textView

        container.addSubview(scrollView)

        // 延迟让 textView 成为 firstResponder，使选择可用
        DispatchQueue.main.async {
            self.makeFirstResponder(textView)
        }
    }

    // MARK: - Media Preview (Video/Audio)

    private func setupMediaPreview(_ item: FileItem, in container: NSView) {
        let player = AVPlayer(url: item.url)
        let playerView = AVPlayerView()
        playerView.player = player
        playerView.controlsStyle = .inline
        playerView.frame = container.bounds
        playerView.autoresizingMask = [.width, .height]
        container.addSubview(playerView)

        // 自动播放
        player.play()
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

    // MARK: - Key Monitor (Space 关闭、Escape 关闭)

    private func setupKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self, self.isVisible else { return event }

            // Escape 关闭
            if event.keyCode == 53 {
                self.close()
                QuickLookWindow.shared = nil
                return nil
            }
            // Space 关闭（不让它传到全局 monitor 再开新窗口）
            if event.keyCode == 49 {
                self.close()
                QuickLookWindow.shared = nil
                return nil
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
