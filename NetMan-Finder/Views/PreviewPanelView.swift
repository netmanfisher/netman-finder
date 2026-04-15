import SwiftUI
import AppKit

/// 右侧预览/信息面板（四个窗格共享）
struct PreviewPanelView: View {
    let item: FileItem?
    let currentPath: String

    /// 可预览的文本文件扩展名
    private static let textExtensions: Set<String> = [
        "txt", "md", "markdown", "swift", "py", "js", "ts", "java", "c", "cpp", "h", "hpp",
        "html", "css", "json", "xml", "yaml", "yml", "toml", "ini", "cfg", "conf",
        "sh", "bash", "zsh", "fish", "bat", "ps1",
        "rb", "go", "rs", "kt", "scala", "lua", "pl", "php",
        "sql", "graphql", "vue", "jsx", "tsx", "svelte",
        "gitignore", "env", "dockerfile", "makefile", "cmake",
        "log", "csv", "tsv", "rtf",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 标题
            Text("预览")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 8)

            if let item = item {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // 预览区域
                        previewSection(item)

                        Divider()

                        // 文件信息
                        fileInfo(item)
                    }
                    .padding(12)
                }
            } else {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "doc")
                        .font(.system(size: 36))
                        .foregroundColor(.secondary.opacity(0.5))
                    Text("选择文件查看详情")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    // MARK: - Preview Section

    @ViewBuilder
    private func previewSection(_ item: FileItem) -> some View {
        // 文件夹不预览内容
        if item.isDirectory {
            systemIconPreview(item)
        } else if isImageFile(item) {
            imagePreview(item)
        } else if isTextFile(item) {
            textPreview(item)
        } else {
            systemIconPreview(item)
        }
    }

    // MARK: - Image Preview

    @ViewBuilder
    private func imagePreview(_ item: FileItem) -> some View {
        VStack(spacing: 8) {
            if let thumbnail = loadThumbnail(item) {
                Image(nsImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 216, maxHeight: 180)
                    .cornerRadius(6)
                    .shadow(color: .black.opacity(0.1), radius: 2, y: 1)
            } else {
                systemIconPreview(item)
            }

            Text(item.name)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Text Preview

    @ViewBuilder
    private func textPreview(_ item: FileItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(item.name)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)

            let content = loadTextContent(item)
            if content.isEmpty {
                Text("(空文件)")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            } else {
                // 用 NSTextView 包装，支持选择和复制
                TextPreviewView(text: content)
                    .frame(maxWidth: .infinity, minHeight: 100, maxHeight: 300)
                    .cornerRadius(4)
            }
        }
    }

    private func loadTextContent(_ item: FileItem) -> String {
        guard let data = try? Data(contentsOf: item.url),
              let content = String(data: data, encoding: .utf8) else {
            return ""
        }
        // 限制预览长度，避免大文件卡顿
        let maxChars = 10000
        if content.count > maxChars {
            return String(content.prefix(maxChars)) + "\n\n... (文件过长，仅显示前部分)"
        }
        return content
    }

    // MARK: - Icon Preview

    private func loadThumbnail(_ item: FileItem) -> NSImage? {
        let imageExtensions = ["jpg", "jpeg", "png", "gif", "bmp", "tiff", "tif", "heic", "webp", "svg", "ico"]
        let ext = item.url.pathExtension.lowercased()
        guard imageExtensions.contains(ext) else { return nil }

        guard let source = CGImageSourceCreateWithURL(item.url as CFURL, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceThumbnailMaxPixelSize: 400,
                kCGImageSourceCreateThumbnailFromImageAlways: true,
              ] as CFDictionary) else {
            return nil
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    @ViewBuilder
    private func systemIconPreview(_ item: FileItem) -> some View {
        let icon = {
            let img = NSWorkspace.shared.icon(forFile: item.url.path)
            img.size = NSSize(width: 64, height: 64)
            return img
        }()
        VStack(spacing: 8) {
            Image(nsImage: icon)
                .frame(maxWidth: 196, maxHeight: 100)
            Text(item.name)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: - File Type Check

    private func isImageFile(_ item: FileItem) -> Bool {
        let exts: Set<String> = ["jpg", "jpeg", "png", "gif", "bmp", "tiff", "tif", "heic", "webp", "svg", "ico"]
        return exts.contains(item.url.pathExtension.lowercased())
    }

    private func isTextFile(_ item: FileItem) -> Bool {
        let ext = item.url.pathExtension.lowercased()
        let name = item.name.lowercased()
        return Self.textExtensions.contains(ext)
            || name == "dockerfile"
            || name == "makefile"
            || name == "cmakelists.txt"
            || name.hasPrefix(".")
    }

    // MARK: - File Info

    @ViewBuilder
    private func fileInfo(_ item: FileItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            infoRow(label: "类型", value: item.isDirectory ? "文件夹" : kindString(item))
            if let size = item.fileSize, !item.isDirectory {
                infoRow(label: "大小", value: Int64(size).fileSizeString)
            }
            if let date = item.modificationDate {
                infoRow(label: "修改日期", value: date.shortDateString)
            }
            infoRow(label: "路径", value: item.url.deletingLastPathComponent().path)

            Divider()

            let attrs = try? FileManager.default.attributesOfItem(atPath: item.url.path)
            if let created = attrs?[.creationDate] as? Date {
                infoRow(label: "创建日期", value: created.shortDateString)
            }
        }
    }

    private func kindString(_ item: FileItem) -> String {
        let ext = item.url.pathExtension.lowercased()
        let kindMap: [String: String] = [
            "jpg": "JPEG 图片", "jpeg": "JPEG 图片", "png": "PNG 图片",
            "gif": "GIF 图片", "bmp": "BMP 图片", "tiff": "TIFF 图片",
            "heic": "HEIC 图片", "webp": "WebP 图片", "svg": "SVG 图片",
            "pdf": "PDF 文档", "doc": "Word 文档", "docx": "Word 文档",
            "xls": "Excel 表格", "xlsx": "Excel 表格",
            "ppt": "PPT 演示", "pptx": "PPT 演示",
            "txt": "纯文本", "md": "Markdown 文本",
            "html": "HTML 文件", "css": "CSS 样式表", "js": "JavaScript",
            "swift": "Swift 源码", "py": "Python 源码", "java": "Java 源码",
            "zip": "ZIP 压缩包", "rar": "RAR 压缩包", "7z": "7z 压缩包",
            "dmg": "DMG 镜像", "pkg": "安装包", "app": "应用程序",
            "mp3": "MP3 音频", "mp4": "MP4 视频", "mov": "MOV 视频",
            "wav": "WAV 音频", "avi": "AVI 视频",
        ]
        return kindMap[ext] ?? "文件"
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 4) {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .frame(width: 52, alignment: .trailing)
            Text(value)
                .font(.system(size: 11))
                .foregroundColor(.primary)
                .lineLimit(3)
            Spacer()
        }
    }
}

// MARK: - NSTextView wrapper (支持选择和复制)

struct TextPreviewView: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .bezelBorder

        let textView = NSTextView()
        textView.string = text
        textView.isEditable = false
        textView.isSelectable = true
        textView.backgroundColor = NSColor.textBackgroundColor
        textView.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        textView.textColor = NSColor.textColor
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.textContainerInset = NSSize(width: 6, height: 6)

        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        if textView.string != text {
            textView.string = text
        }
    }
}
