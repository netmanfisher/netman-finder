import SwiftUI

// MARK: - 可拖动分隔线

struct HDragDivider: View {
    @Binding var position: CGFloat
    let range: ClosedRange<CGFloat>
    @State private var isDragging = false
    @State private var isHovering = false
    @State private var startPos: CGFloat = 0

    var body: some View {
        ZStack {
            Color.clear.frame(width: 10)
            RoundedRectangle(cornerRadius: 0.5)
                .fill(isHovering || isDragging
                    ? Color.accentColor.opacity(0.4)
                    : Color(nsColor: .separatorColor).opacity(0.6))
                .frame(width: isHovering || isDragging ? 2 : 1)
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovering = hovering
            if hovering { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if !isDragging {
                        isDragging = true
                        startPos = position
                    }
                    let newPos = startPos + value.translation.width
                    position = min(range.upperBound, max(range.lowerBound, newPos))
                }
                .onEnded { _ in
                    isDragging = false
                }
        )
    }
}

struct VDragDivider: View {
    @Binding var position: CGFloat
    let range: ClosedRange<CGFloat>
    @State private var isDragging = false
    @State private var isHovering = false
    @State private var startPos: CGFloat = 0

    var body: some View {
        ZStack {
            Color.clear.frame(height: 10)
            RoundedRectangle(cornerRadius: 0.5)
                .fill(isHovering || isDragging
                    ? Color.accentColor.opacity(0.4)
                    : Color(nsColor: .separatorColor).opacity(0.6))
                .frame(height: isHovering || isDragging ? 2 : 1)
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovering = hovering
            if hovering { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if !isDragging {
                        isDragging = true
                        startPos = position
                    }
                    let newPos = startPos + value.translation.height
                    position = min(range.upperBound, max(range.lowerBound, newPos))
                }
                .onEnded { _ in
                    isDragging = false
                }
        )
    }
}

// MARK: - 主窗口

struct MainWindowView: View {
    // 四个窗格的标签管理器
    @StateObject private var topLeftTabs = PaneTabManager.loadTabs(key: "pane1", fallbackPath: Self.savedPath("pane1"))
    @StateObject private var topRightTabs = PaneTabManager.loadTabs(key: "pane2", fallbackPath: Self.savedPath("pane2"))
    @StateObject private var bottomLeftTabs = PaneTabManager.loadTabs(key: "pane3", fallbackPath: Self.savedPath("pane3"))
    @StateObject private var bottomRightTabs = PaneTabManager.loadTabs(key: "pane4", fallbackPath: Self.savedPath("pane4"))

    @State private var activePane: ActivePane = .topLeft
    @FocusState private var focusedPane: ActivePane?

    // 主题
    @AppStorage("appTheme") private var theme: AppTheme = .light

    // 可拖动分隔线位置
    @State private var leftWidth: CGFloat = Self.savedCGFloat("leftWidth", default: 220)
    @State private var sidebarHeight: CGFloat = Self.savedCGFloat("sidebarHeight", default: 384)
    @State private var topRowHeight: CGFloat = Self.savedCGFloat("topRowHeight", default: 384)
    @State private var leftColWidth: CGFloat = Self.savedCGFloat("leftColWidth", default: 490)

    // 侧边栏收藏
    @AppStorage("sidebarFavorites") private var favoritesData: Data = Data()
    @State private var favorites: [SidebarItem] = defaultFavorites

    // MARK: - 状态保存与恢复

    private static func savedPath(_ key: String) -> URL {
        let path = UserDefaults.standard.string(forKey: key) ?? URL.userHome.path
        return URL(fileURLWithPath: path)
    }

    private static func savedCGFloat(_ key: String, default value: CGFloat) -> CGFloat {
        let v = UserDefaults.standard.double(forKey: key)
        return v == 0 ? value : CGFloat(v)
    }

    enum ActivePane: String, CaseIterable {
        case topLeft, topRight, bottomLeft, bottomRight
    }

    var body: some View {
        VStack(spacing: 0) {
            // 顶部工具栏
            ToolbarView(
                viewMode: Binding(
                    get: { activeViewModel().viewMode },
                    set: { activeViewModel().viewMode = $0 }
                ),
                sortField: Binding(
                    get: { activeViewModel().sortField },
                    set: { field in
                        let vm = activeViewModel()
                        vm.sortField = field
                        vm.sortItems(by: field, ascending: vm.sortAscending)
                    }
                ),
                sortAscending: Binding(
                    get: { activeViewModel().sortAscending },
                    set: { asc in
                        let vm = activeViewModel()
                        vm.sortAscending = asc
                        vm.sortItems(by: vm.sortField, ascending: asc)
                    }
                ),
                theme: $theme,
                onNewFolder: { newFolderAction() },
                onToggleHidden: { toggleHiddenFiles() }
            )

            Divider()

            // 主内容区
            HStack(spacing: 0) {
                // 左侧面板：收藏(上) + 预览(下)
                VStack(spacing: 0) {
                    SidebarView(
                        favorites: $favorites,
                        onNavigate: { path in
                            activeViewModel().navigateToPath(path)
                        }
                    )
                    .frame(height: sidebarHeight)

                    VDragDivider(position: $sidebarHeight, range: 100...600)

                    PreviewPanelView(
                        item: activeViewModel().selectedItem,
                        currentPath: activeViewModel().currentPath.path
                    )
                }
                .frame(width: leftWidth)

                HDragDivider(position: $leftWidth, range: 150...500)

                // 右侧 2x2 窗格
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        makePane(tabManager: topLeftTabs, pane: .topLeft)
                            .frame(width: leftColWidth)

                        HDragDivider(position: $leftColWidth, range: 150...800)

                        makePane(tabManager: topRightTabs, pane: .topRight)
                    }
                    .frame(height: topRowHeight)

                    VDragDivider(position: $topRowHeight, range: 100...600)

                    HStack(spacing: 0) {
                        makePane(tabManager: bottomLeftTabs, pane: .bottomLeft)
                            .frame(width: leftColWidth)

                        HDragDivider(position: $leftColWidth, range: 150...800)

                        makePane(tabManager: bottomRightTabs, pane: .bottomRight)
                    }
                }
            }
        }
        .onAppear {
            focusedPane = .topLeft
            loadFavorites()
            setupNotificationObservers()
        }
        // 焦点变化时同步激活窗格（仅当焦点明确指向某个窗格时才更新）
        .onChange(of: focusedPane) { newPane in
            if let pane = newPane, pane != activePane {
                activePane = pane
            }
        }
        // 确保 focusedPane 跟随 activePane（防止操作后焦点丢失）
        .onChange(of: activePane) { newActive in
            if focusedPane != newActive {
                focusedPane = newActive
            }
        }
        // 保存标签状态
        .onChange(of: topLeftTabs.currentPath) { _ in savePaths() }
        .onChange(of: topRightTabs.currentPath) { _ in savePaths() }
        .onChange(of: bottomLeftTabs.currentPath) { _ in savePaths() }
        .onChange(of: bottomRightTabs.currentPath) { _ in savePaths() }
        .onChange(of: topLeftTabs.activeTabIndex) { _ in savePaths() }
        .onChange(of: topRightTabs.activeTabIndex) { _ in savePaths() }
        .onChange(of: bottomLeftTabs.activeTabIndex) { _ in savePaths() }
        .onChange(of: bottomRightTabs.activeTabIndex) { _ in savePaths() }
        // 保存分隔线位置
        .onChange(of: leftWidth) { _ in UserDefaults.standard.set(Double(leftWidth), forKey: "leftWidth") }
        .onChange(of: sidebarHeight) { _ in UserDefaults.standard.set(Double(sidebarHeight), forKey: "sidebarHeight") }
        .onChange(of: topRowHeight) { _ in UserDefaults.standard.set(Double(topRowHeight), forKey: "topRowHeight") }
        .onChange(of: leftColWidth) { _ in UserDefaults.standard.set(Double(leftColWidth), forKey: "leftColWidth") }
        .preferredColorScheme(theme.colorScheme)
        .background(
            theme.tintOverlay.map { tint in
                tint.ignoresSafeArea()
            }
        )
        .overlay(
            Group {
                if let tint = theme.tintOverlay {
                    tint.allowsHitTesting(false)
                }
            }
        )
    }

    // MARK: - Pane Builder

    @ViewBuilder
    private func makePane(tabManager: PaneTabManager, pane: ActivePane) -> some View {
        FilePaneView(
            tabManager: tabManager,
            isActive: activePane == pane,
            focusBorderColor: theme.focusBorderColor,
            onFocus: {
                activePane = pane
                focusedPane = pane
            },
            onDropFiles: { urls, targetVM in handleDrop(urls: urls, to: targetVM) }
        )
        .focused($focusedPane, equals: pane)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func activeViewModel() -> FilePaneViewModel {
        activeTabManager().activeViewModel
    }

    private func activeTabManager() -> PaneTabManager {
        switch activePane {
        case .topLeft: return topLeftTabs
        case .topRight: return topRightTabs
        case .bottomLeft: return bottomLeftTabs
        case .bottomRight: return bottomRightTabs
        }
    }

    // MARK: - Actions

    private func newFolderAction() {
        let alert = NSAlert()
        alert.messageText = "新建文件夹"
        alert.informativeText = "请输入文件夹名称："
        alert.addButton(withTitle: "创建")
        alert.addButton(withTitle: "取消")

        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        input.stringValue = "未命名文件夹"
        alert.accessoryView = input

        guard let window = NSApp.keyWindow else { return }
        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn {
                let name = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                Task { @MainActor in
                    await activeViewModel().createFolder(name: name)
                }
            }
        }
    }

    private func toggleHiddenFiles() {
        let vm = activeViewModel()
        vm.showHidden.toggle()
        vm.loadDirectory()
    }

    // MARK: - Drag & Drop（始终移动，刷新所有窗格所有标签）

    private func handleDrop(urls: [URL], to targetVM: FilePaneViewModel) -> Bool {
        guard let sourceURL = urls.first else { return false }
        let isSameVolume = FileService.isSameVolume(sourceURL, targetVM.currentPath)
        Task { @MainActor in
            do {
                if isSameVolume {
                    _ = try await FileService.moveItem(from: sourceURL, to: targetVM.currentPath)
                } else {
                    _ = try await FileService.copyItem(from: sourceURL, to: targetVM.currentPath)
                    try await FileService.deleteItemPermanently(at: sourceURL)
                }
            } catch {
                targetVM.errorMessage = "移动失败: \(error.localizedDescription)"
            }
            // 刷新所有窗格的所有标签
            for tm in [topLeftTabs, topRightTabs, bottomLeftTabs, bottomRightTabs] {
                for vm in tm.tabs {
                    vm.loadDirectory()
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

    // MARK: - Notification Observers

    private func setupNotificationObservers() {
        NotificationCenter.default.addObserver(
            forName: .quickLookSelected, object: nil, queue: .main
        ) { [self] _ in
            activeViewModel().quickLookSelected()
        }
        NotificationCenter.default.addObserver(
            forName: .navigateUp, object: nil, queue: .main
        ) { [self] _ in
            activeViewModel().navigateUp()
        }
        NotificationCenter.default.addObserver(
            forName: .createFolder, object: nil, queue: .main
        ) { [self] _ in
            newFolderAction()
        }
        NotificationCenter.default.addObserver(
            forName: .toggleHiddenFiles, object: nil, queue: .main
        ) { [self] _ in
            toggleHiddenFiles()
        }
        NotificationCenter.default.addObserver(
            forName: .newTab, object: nil, queue: .main
        ) { [self] _ in
            activeTabManager().addTab()
        }
        NotificationCenter.default.addObserver(
            forName: .closeTab, object: nil, queue: .main
        ) { [self] _ in
            let tm = activeTabManager()
            tm.closeTab(index: tm.activeTabIndex)
        }
        // 全选：只发给活跃窗格的 coordinator
        NotificationCenter.default.addObserver(
            forName: .selectAllFiles, object: nil, queue: .main
        ) { [self] _ in
            let vm = activeViewModel()
            NotificationCenter.default.post(name: .doSelectAll, object: ObjectIdentifier(vm))
        }
        // 拷贝：如果正在编辑文本框，走系统标准复制，不拦截
        NotificationCenter.default.addObserver(
            forName: .doCopy, object: nil, queue: .main
        ) { [self] _ in
            if NSApp.keyWindow?.firstResponder is NSText { return }
            let vm = activeViewModel()
            guard let item = vm.selectedItem else { return }
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setData(item.url.dataRepresentation, forType: .fileURL)
            pb.setString(item.url.path, forType: .string)
        }
        // 粘贴：如果正在编辑文本框，走系统标准粘贴，不拦截
        NotificationCenter.default.addObserver(
            forName: .doPaste, object: nil, queue: .main
        ) { [self] _ in
            if NSApp.keyWindow?.firstResponder is NSText { return }
            let vm = activeViewModel()
            guard let fileURLs = NSPasteboard.general.readObjects(
                forClasses: [NSURL.self],
                options: [.urlReadingFileURLsOnly: true]
            ) as? [URL], !fileURLs.isEmpty else { return }
            let destDir = vm.currentPath
            Task { @MainActor in
                for sourceURL in fileURLs {
                    do {
                        _ = try await FileService.copyItem(from: sourceURL, to: destDir)
                    } catch {
                        vm.errorMessage = "粘贴失败: \(error.localizedDescription)"
                    }
                }
                vm.loadDirectory()
            }
        }

        // QuickLook 导航回调
        QuickLookWindow.onNavigate = { [self] item in
            let vm = activeViewModel()
            if let idx = vm.items.firstIndex(where: { $0.id == item.id }) {
                vm.selectedIndex = idx
                vm.selectedItem = item
            }
        }

        // 上下键切换文件
        NotificationCenter.default.addObserver(
            forName: .selectNextFile, object: nil, queue: .main
        ) { [self] _ in
            navigateSelection(delta: 1)
        }
        NotificationCenter.default.addObserver(
            forName: .selectPreviousFile, object: nil, queue: .main
        ) { [self] _ in
            navigateSelection(delta: -1)
        }
    }

    private func navigateSelection(delta: Int) {
        let vm = activeViewModel()
        let displayed = vm.displayedItems
        guard !displayed.isEmpty else { return }
        var newIndex: Int
        if let current = vm.selectedIndex {
            newIndex = current + delta
            newIndex = max(0, min(displayed.count - 1, newIndex))
        } else {
            newIndex = delta > 0 ? 0 : displayed.count - 1
        }
        vm.selectedIndex = newIndex
        vm.selectedItem = displayed[newIndex]
    }

    private func savePaths() {
        topLeftTabs.saveTabs(key: "pane1")
        topRightTabs.saveTabs(key: "pane2")
        bottomLeftTabs.saveTabs(key: "pane3")
        bottomRightTabs.saveTabs(key: "pane4")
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
    SidebarItem(name: "WORK", icon: "💻", path: "/Volumes/WORK"),
    SidebarItem(name: "OTHERS", icon: "💿", path: "/Volumes/OTHERS"),
    SidebarItem(name: "外接磁盘", icon: "💾", path: "/Volumes"),
]

// MARK: - Sidebar View

struct SidebarView: View {
    @Binding var favorites: [SidebarItem]
    let onNavigate: (String) -> Void
    @AppStorage("appTheme") private var theme: AppTheme = .light
    @State private var showAddSheet = false
    @State private var newName = ""
    @State private var newPath = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("收藏")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)
                Spacer()
                Button(action: {
                    newName = ""
                    newPath = ""
                    showAddSheet = true
                }) {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("添加收藏")
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 6)

            List {
                ForEach(favorites) { item in
                    Button(action: {
                        onNavigate(item.path)
                    }) {
                        HStack(spacing: 8) {
                            Text(item.icon)
                                .font(.system(size: 14))
                            Text(item.name)
                                .font(.system(size: 12))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.vertical, 3)
                        .padding(.horizontal, 6)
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
            .scrollContentBackground(.hidden)
        }
        .background(theme.panelBackground)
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
