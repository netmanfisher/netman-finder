import SwiftUI

/// 主窗口：左侧导航 + 2x2 四窗格布局
struct MainWindowView: View {
    @StateObject private var topLeftVM = FilePaneViewModel()
    @StateObject private var topRightVM = FilePaneViewModel()
    @StateObject private var bottomLeftVM = FilePaneViewModel()
    @StateObject private var bottomRightVM = FilePaneViewModel()

    @State private var activePane: ActivePane = .topLeft
    @FocusState private var focusedPane: ActivePane?

    // 侧边栏收藏（可自定义）
    @AppStorage("sidebarFavorites") private var favoritesData: Data = Data()
    @State private var favorites: [SidebarItem] = defaultFavorites

    enum ActivePane: String, CaseIterable {
        case topLeft, topRight, bottomLeft, bottomRight
    }

    var body: some View {
        HStack(spacing: 0) {
            // 左侧导航栏
            SidebarView(
                favorites: $favorites,
                onNavigate: { path in
                    activeViewModel().navigateToPath(path)
                }
            )

            Divider()

            // 右侧 2x2 窗格
            VStack(spacing: 1) {
                HStack(spacing: 1) {
                    makePane(vm: topLeftVM, pane: .topLeft)
                    makePane(vm: topRightVM, pane: .topRight)
                }
                HStack(spacing: 1) {
                    makePane(vm: bottomLeftVM, pane: .bottomLeft)
                    makePane(vm: bottomRightVM, pane: .bottomRight)
                }
            }
            .background(Color(nsColor: .separatorColor))
        }
        .onAppear {
            focusedPane = .topLeft
            loadFavorites()
        }
    }

    // MARK: - Pane Builder

    @ViewBuilder
    private func makePane(vm: FilePaneViewModel, pane: ActivePane) -> some View {
        FilePaneView(
            viewModel: vm,
            isActive: activePane == pane,
            onFocus: {
                activePane = pane
                focusedPane = pane
            },
            onDropFiles: { urls, targetVM in handleDrop(urls: urls, to: targetVM) },
            onNavigateUp: { vm.navigateUp() }
        )
        .focused($focusedPane, equals: pane)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func activeViewModel() -> FilePaneViewModel {
        switch activePane {
        case .topLeft: return topLeftVM
        case .topRight: return topRightVM
        case .bottomLeft: return bottomLeftVM
        case .bottomRight: return bottomRightVM
        }
    }

    private func handleDrop(urls: [URL], to targetVM: FilePaneViewModel) -> Bool {
        guard let sourceURL = urls.first else { return false }
        Task { @MainActor in
            let destDir = targetVM.currentPath
            if FileService.isSameVolume(sourceURL, destDir) {
                do {
                    _ = try await FileService.moveItem(from: sourceURL, to: destDir)
                    targetVM.loadDirectory()
                } catch {
                    targetVM.errorMessage = "移动失败: \(error.localizedDescription)"
                }
            } else {
                do {
                    _ = try await FileService.copyItem(from: sourceURL, to: destDir)
                    targetVM.loadDirectory()
                } catch {
                    targetVM.errorMessage = "复制失败: \(error.localizedDescription)"
                }
            }
        }
        return true
    }

    // MARK: - Favorites Persistence

    private func loadFavorites() {
        if let decoded = try? JSONDecoder().decode([SidebarItem].self, from: favoritesData), !decoded.isEmpty {
            favorites = decoded
        }
    }

    private func saveFavorites() {
        if let encoded = try? JSONEncoder().encode(favorites) {
            favoritesData = encoded
        }
    }
}

// MARK: - Sidebar Item

struct SidebarItem: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let icon: String
    let path: String

    init(name: String, icon: String, path: String) {
        self.id = UUID()
        self.name = name
        self.icon = icon
        self.path = path
    }
}

let defaultFavorites: [SidebarItem] = [
    SidebarItem(name: "主目录", icon: "🏠", path: URL.userHome.path),
    SidebarItem(name: "桌面", icon: "🖥", path: URL.userHome.appendingPathComponent("Desktop").path),
    SidebarItem(name: "下载", icon: "⬇️", path: URL.userHome.appendingPathComponent("Downloads").path),
    SidebarItem(name: "文稿", icon: "📄", path: URL.userHome.appendingPathComponent("Documents").path),
    SidebarItem(name: "外接磁盘", icon: "💾", path: "/Volumes"),
]

// MARK: - Sidebar View

struct SidebarView: View {
    @Binding var favorites: [SidebarItem]
    let onNavigate: (String) -> Void
    @State private var showAddSheet = false
    @State private var newName = ""
    @State private var newPath = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 标题
            Text("收藏")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 8)

            // 收藏列表
            List {
                ForEach(favorites) { item in
                    Button(action: {
                        onNavigate(item.path)
                    }) {
                        HStack(spacing: 8) {
                            Text(item.icon)
                                .font(.system(size: 16))
                            Text(item.name)
                                .font(.system(size: 13))
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("删除", action: {
                            favorites.removeAll { $0.id == item.id }
                        })
                    }
                }
            }
            .listStyle(.sidebar)
            .frame(width: 160)

            Spacer()

            // 添加按钮
            Button(action: {
                newName = ""
                newPath = ""
                showAddSheet = true
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 11))
                    Text("添加收藏")
                        .font(.system(size: 12))
                }
                .foregroundColor(.secondary)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
            .buttonStyle(.plain)
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .frame(minWidth: 140, maxWidth: 180)
        .sheet(isPresented: $showAddSheet) {
            VStack(spacing: 12) {
                Text("添加收藏")
                    .font(.headline)
                TextField("名称", text: $newName)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 240)
                TextField("路径（如 /Users/xxx/Projects）", text: $newPath)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 240)
                HStack(spacing: 12) {
                    Button("取消") { showAddSheet = false }
                    Button("添加") {
                        let name = newName.trimmingCharacters(in: .whitespaces)
                        let path = newPath.trimmingCharacters(in: .whitespaces)
                        if !name.isEmpty, !path.isEmpty {
                            favorites.append(SidebarItem(name: name, icon: "📁", path: path))
                        }
                        showAddSheet = false
                    }
                    .disabled(newName.isEmpty || newPath.isEmpty)
                }
            }
            .padding(20)
            .frame(width: 300)
        }
    }
}
