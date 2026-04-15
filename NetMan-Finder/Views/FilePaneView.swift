import SwiftUI
import AppKit

/// 单个文件窗格（含标签栏）
struct FilePaneView: View {
    @ObservedObject var tabManager: PaneTabManager
    let isActive: Bool
    var focusBorderColor: Color = Color.red
    let onFocus: () -> Void
    let onDropFiles: ([URL], FilePaneViewModel) -> Bool

    var body: some View {
        VStack(spacing: 0) {
            TabBarView(tabManager: tabManager)
            Divider()

            // 标签内容 — 切换标签时重建
            paneContent
                .id(tabManager.activeTabIndex)
                .onAppear {
                    if tabManager.activeViewModel.items.isEmpty {
                        tabManager.activeViewModel.loadDirectory()
                    }
                }
        }
        .background(Color(nsColor: AppConstants.backgroundColor))
        .overlay(
            RoundedRectangle(cornerRadius: 3)
                .stroke(
                    isActive
                        ? focusBorderColor.opacity(0.8)
                        : Color(nsColor: .separatorColor).opacity(0.5),
                    lineWidth: isActive ? AppConstants.focusBorderWidth : 0.5
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .onTapGesture { onFocus() }
        .focusable()
    }

    // MARK: - 标签内容

    @ViewBuilder
    private var paneContent: some View {
        let vm = tabManager.activeViewModel

        PathBarView(viewModel: vm)
        Divider()

        if vm.isLoading && vm.items.isEmpty {
            ProgressView("加载中...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if vm.displayedItems.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: vm.searchQuery.isEmpty ? "folder" : "magnifyingglass")
                    .font(.system(size: 32, weight: .light))
                    .foregroundColor(.secondary.opacity(0.5))
                Text(vm.searchQuery.isEmpty ? "空文件夹" : "没有匹配的文件")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            contentView(vm: vm)
        }
    }

    @ViewBuilder
    private func contentView(vm: FilePaneViewModel) -> some View {
        switch vm.viewMode {
        case .list:
            FileTableView(
                items: vm.displayedItems,
                selectedIndex: Binding(
                    get: { vm.selectedIndex },
                    set: { vm.selectedIndex = $0 }
                ),
                selectedItem: Binding(
                    get: { vm.selectedItem },
                    set: { vm.selectedItem = $0 }
                ),
                onDoubleClick: { item in handleDoubleClick(item) },
                onDropFiles: onDropFiles,
                onFocus: onFocus,
                onNavigateUp: { vm.navigateUp() },
                viewModel: vm,
                sortField: vm.sortField,
                sortAscending: vm.sortAscending,
                onSortChange: { field in vm.toggleSort(field: field) }
            )
        case .icon:
            IconGridView(
                items: vm.displayedItems,
                selectedIndex: Binding(
                    get: { vm.selectedIndex },
                    set: { vm.selectedIndex = $0 }
                ),
                selectedItem: Binding(
                    get: { vm.selectedItem },
                    set: { vm.selectedItem = $0 }
                ),
                onDoubleClick: { item in handleDoubleClick(item) },
                onFocus: onFocus,
                viewModel: vm
            )
        }
    }

    private func handleDoubleClick(_ item: FileItem) {
        let vm = tabManager.activeViewModel
        if item.isDirectory {
            vm.navigateInto(item)
        } else if ArchiveService.isArchive(item.url) {
            Task { await vm.browseArchive(item) }
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }
}
