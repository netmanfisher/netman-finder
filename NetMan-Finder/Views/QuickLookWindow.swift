import SwiftUI
import AppKit
import AVKit
import AVFoundation
import WebKit
import Quartz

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
        } else {
            // PDF、Word、Excel、PPT、文本等全部用系统 QLPreviewView 渲染
            setupQLPreview(item, in: container)
        }
    }

    // MARK: - Image Preview

    private func setupImagePreview(_ item: FileItem, in container: NSView) {
        guard let image = NSImage(contentsOf: item.url) else {
            setupQLPreview(item, in: container)
            return
        }

        let imageView = NSImageView()
        imageView.image = image
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.frame = container.bounds
        imageView.autoresizingMask = [.width, .height]
        container.addSubview(imageView)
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

    // MARK: - QLPreviewView（PDF、Excel、PPT、文本等）+ Word 特殊处理

    private func isWordFile(_ item: FileItem) -> Bool {
        let exts: Set<String> = ["doc", "docx", "rtf", "odt"]
        return exts.contains(item.url.pathExtension.lowercased())
    }

    private func setupQLPreview(_ item: FileItem, in container: NSView) {
        // Word 文件用 textutil 转 HTML，QLPreviewView 对 Word 支持不好
        if isWordFile(item) {
            setupWordPreview(item, in: container)
            return
        }
        let previewView = QLPreviewView()
        previewView.frame = container.bounds
        previewView.autoresizingMask = [.width, .height]
        previewView.previewItem = item.url as NSURL
        container.addSubview(previewView)
    }

    /// Word 预览：优先转 PDF（保留图片和排版），失败则转 HTML
    private func setupWordPreview(_ item: FileItem, in container: NSView) {
        DispatchQueue.global(qos: .userInitiated).async {
            let tempDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("NetMan-Finder-Word-\(UUID().uuidString.prefix(8))")
            try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

            // 尝试 textutil 转 PDF
            let outputPDF = tempDir.appendingPathComponent("preview.pdf")
            let pdfProcess = Process()
            pdfProcess.executableURL = URL(fileURLWithPath: "/usr/bin/textutil")
            pdfProcess.arguments = ["-convert", "pdf", "-output", outputPDF.path, item.url.path]

            do {
                try pdfProcess.run()
                pdfProcess.waitUntilExit()

                if pdfProcess.terminationStatus == 0 && FileManager.default.fileExists(atPath: outputPDF.path) {
                    // PDF 转换成功，用 QLPreviewView 显示
                    DispatchQueue.main.async {
                        let previewView = QLPreviewView()
                        previewView.frame = container.bounds
                        previewView.autoresizingMask = [.width, .height]
                        previewView.previewItem = outputPDF as NSURL
                        container.addSubview(previewView)
                    }
                    return
                }
            } catch {}

            // PDF 失败，回退到 HTML
            DispatchQueue.main.async { self.fallbackQL(item, in: container) }
        }
    }

    private func fallbackQL(_ item: FileItem, in container: NSView) {
        let previewView = QLPreviewView()
        previewView.frame = container.bounds
        previewView.autoresizingMask = [.width, .height]
        previewView.previewItem = item.url as NSURL
        container.addSubview(previewView)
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
}
