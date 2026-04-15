import Foundation

/// 压缩包浏览服务：临时解压到缓存目录，浏览完清理
enum ArchiveService {

    // 支持的压缩包扩展名
    static let supportedExtensions: Set<String> = [
        "zip", "tar", "gz", "tgz", "bz2", "xz", "tar.gz", "tar.bz2", "tar.xz",
    ]

    /// 判断文件是否为可浏览的压缩包
    static func isArchive(_ url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased()
        let ext = url.pathExtension.lowercased()

        // 先检查复合扩展名
        if name.hasSuffix(".tar.gz") || name.hasSuffix(".tar.bz2") || name.hasSuffix(".tar.xz") {
            return true
        }
        return supportedExtensions.contains(ext)
    }

    /// 缓存目录
    private static let cacheDirectory: URL = {
        let cacheDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("NetMan-Finder-Archives", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        return cacheDir
    }()

    /// 解压压缩包到临时目录，返回解压后的目录 URL
    static func extract(archive url: URL) async throws -> URL {
        let ext = url.pathExtension.lowercased()
        let name = url.deletingPathExtension().lastPathComponent

        // 创建唯一的临时目录
        let tempDir = cacheDirectory
            .appendingPathComponent("\(name)-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        switch ext {
        case "zip":
            return try await extractZip(at: url, to: tempDir)
        case "tar", "gz", "tgz", "bz2", "xz":
            return try await extractTar(at: url, to: tempDir)
        default:
            // 检查复合扩展名
            let name = url.lastPathComponent.lowercased()
            if name.hasSuffix(".tar.gz") || name.hasSuffix(".tar.bz2") || name.hasSuffix(".tar.xz") {
                return try await extractTar(at: url, to: tempDir)
            }
            throw ArchiveError.unsupportedFormat
        }
    }

    /// 使用 ditto 解压 ZIP
    private static func extractZip(at url: URL, to directory: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                process.arguments = ["-x", "-k", "--sequesterRsrc", "--rsrc", url.path, directory.path]

                do {
                    try process.run()
                    process.waitUntilExit()

                    if process.terminationStatus == 0 {
                        // ditto 解压到目录内，返回内容
                        let contents = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isDirectoryKey])
                        if contents.count == 1 {
                            let rv = try? contents[0].resourceValues(forKeys: [.isDirectoryKey])
                            if rv?.isDirectory == true {
                                continuation.resume(returning: contents[0])
                                return
                            }
                        }
                        continuation.resume(returning: directory)
                    } else {
                        continuation.resume(throwing: ArchiveError.extractionFailed)
                    }
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// 使用 tar 解压
    private static func extractTar(at url: URL, to directory: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
                process.arguments = ["-xf", url.path, "-C", directory.path]

                do {
                    try process.run()
                    process.waitUntilExit()

                    if process.terminationStatus == 0 {
                        let contents = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isDirectoryKey])
                        if contents.count == 1 {
                            let rv = try? contents[0].resourceValues(forKeys: [.isDirectoryKey])
                            if rv?.isDirectory == true {
                                continuation.resume(returning: contents[0])
                                return
                            }
                        }
                        continuation.resume(returning: directory)
                    } else {
                        continuation.resume(throwing: ArchiveError.extractionFailed)
                    }
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// 清理所有缓存
    static func cleanCache() {
        try? FileManager.default.removeItem(at: cacheDirectory)
    }
}

enum ArchiveError: LocalizedError {
    case unsupportedFormat
    case extractionFailed

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat: return "不支持的压缩包格式"
        case .extractionFailed: return "解压失败"
        }
    }
}
