import Foundation
import AppKit

/// 文件操作服务（全部 async/await，后台执行）
enum FileService {

    // MARK: - 移至废纸篓

    static func trashItem(at url: URL) async throws -> URL? {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    var resultURL: NSURL?
                    try FileManager.default.trashItem(at: url, resultingItemURL: &resultURL)
                    continuation.resume(returning: resultURL as? URL)
                } catch {
                    let nsError = error as NSError
                    if nsError.domain == NSCocoaErrorDomain &&
                        nsError.code == NSFileWriteNoPermissionError {
                        continuation.resume(throwing: FileServiceError.crossVolumeTrashFailed(originalURL: url))
                    } else {
                        continuation.resume(throwing: error)
                    }
                }
            }
        }
    }

    static func deleteItemPermanently(at url: URL) async throws {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try FileManager.default.removeItem(at: url)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    // MARK: - 新建文件夹

    static func createFolder(in directory: URL, name: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let newURL = directory.appendingPathComponent(name)
                do {
                    try FileManager.default.createDirectory(at: newURL, withIntermediateDirectories: false)
                    continuation.resume(returning: newURL)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    // MARK: - 重命名

    static func renameItem(at url: URL, to newName: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let newURL = url.deletingLastPathComponent().appendingPathComponent(newName)
                do {
                    try FileManager.default.moveItem(at: url, to: newURL)
                    continuation.resume(returning: newURL)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    // MARK: - 移动

    static func moveItem(from source: URL, to directory: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let finalDest = uniqueURL(in: directory, for: source.lastPathComponent)
                do {
                    try FileManager.default.moveItem(at: source, to: finalDest)
                    continuation.resume(returning: finalDest)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    // MARK: - 复制

    static func copyItem(from source: URL, to directory: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let finalDest = uniqueURL(in: directory, for: source.lastPathComponent)
                do {
                    try FileManager.default.copyItem(at: source, to: finalDest)
                    continuation.resume(returning: finalDest)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    // MARK: - 辅助

    private static func uniqueURL(in directory: URL, for name: String) -> URL {
        let dest = directory.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: dest.path) { return dest }
        let ext = (name as NSString).pathExtension
        let baseName = (name as NSString).deletingPathExtension
        var counter = 2
        while true {
            let newName = ext.isEmpty ? "\(baseName) \(counter)" : "\(baseName) \(counter).\(ext)"
            let newDest = directory.appendingPathComponent(newName)
            if !FileManager.default.fileExists(atPath: newDest.path) { return newDest }
            counter += 1
        }
    }

    /// 检查两个 URL 是否在同一卷
    static func isSameVolume(_ source: URL, _ destination: URL) -> Bool {
        let srcVol = source.pathPrefix
        let dstVol = destination.pathPrefix
        return srcVol == dstVol
    }
}

// MARK: - Error

enum FileServiceError: LocalizedError {
    case crossVolumeTrashFailed(originalURL: URL)

    var errorDescription: String? {
        switch self {
        case .crossVolumeTrashFailed(let url):
            return "无法将「\(url.lastPathComponent)」移至废纸篓（跨卷限制）。该文件将被永久删除。"
        }
    }
}

// MARK: - URL Volume Helper

private extension URL {
    /// 获取路径的卷前缀（如 "/Volumes/MyDrive" 或 "/"）
    var pathPrefix: String {
        let path = self.standardizedFileURL.path
        if path.hasPrefix("/Volumes/") {
            let components = path.split(separator: "/", omittingEmptySubsequences: false)
            if components.count >= 3 {
                return "/\(components[1])/\(components[2])"
            }
        }
        return "/"
    }
}
