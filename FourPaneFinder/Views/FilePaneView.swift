import SwiftUI
import AppKit

/// 单个文件窗格
struct FilePaneView: View {
    @ObservedObject var viewModel: FilePaneViewModel
    let isActive: Bool
    let viewMode: ToolbarView.ViewMode
    let onFocus: () -> Void
    let onDropFiles: ([URL], FilePaneViewModel) -> Bool
    let onNavigateUp: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            PathBarView(viewModel: viewModel)
            Divider()

            if viewModel.isLoading && viewModel.items.isEmpty {
                ProgressView("加载中...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "folder")
                        .font(.system(size: 36))
                        .foregroundColor(.secondary)
                    Text("空文件夹")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                contentView
            }
        }
        .background(Color(nsColor: AppConstants.backgroundColor))
        .overlay(
            RoundedRectangle(cornerRadius: 0)
                .stroke(
                    isActive ? Color(AppConstants.focusBorderColor) : Color(AppConstants.unfocusBorderColor),
                    lineWidth: isActive ? AppConstants.focusBorderWidth : AppConstants.unfocusBorderWidth
                )
        )
        .onTapGesture { onFocus() }
        .focusable()
        .onAppear {
            if viewModel.items.isEmpty { viewModel.loadDirectory() }
        }
    }

    @ViewBuilder
    private var contentView: some View {
        switch viewMode {
        case .list:
            FileTableView(
                items: viewModel.items,
                selectedIndex: $viewModel.selectedIndex,
                selectedItem: $viewModel.selectedItem,
                onDoubleClick: { item in handleDoubleClick(item) },
                onDropFiles: onDropFiles,
                onFocus: onFocus,
                onNavigateUp: onNavigateUp,
                viewModel: viewModel
            )
        case .icon:
            IconGridView(
                items: viewModel.items,
                selectedIndex: $viewModel.selectedIndex,
                selectedItem: $viewModel.selectedItem,
                onDoubleClick: { item in handleDoubleClick(item) },
                onFocus: onFocus,
                viewModel: viewModel
            )
        }
    }

    private func handleDoubleClick(_ item: FileItem) {
        if item.isDirectory {
            viewModel.navigateInto(item)
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }
}
