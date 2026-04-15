import SwiftUI

/// 地址栏：面包屑导航 + 手动输入 + 快捷访问菜单
struct PathBarView: View {
    @ObservedObject var viewModel: FilePaneViewModel
    @State private var isEditing = false
    @State private var inputPath = ""
    @State private var showQuickAccess = false
    @State private var searchText = ""

    var body: some View {
        HStack(spacing: 6) {
            // 返回上级按钮
            Button(action: {
                viewModel.navigateUp()
            }) {
                Image(systemName: "chevron.up")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 20, height: 20)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color(nsColor: .controlColor))
                    )
            }
            .buttonStyle(.plain)
            .help("返回上一级目录")

            // 路径显示（面包屑）/ 编辑
            if isEditing {
                TextField("输入路径", text: $inputPath, onCommit: {
                    viewModel.navigateToPath(inputPath)
                    isEditing = false
                })
                .font(.system(size: AppConstants.pathBarFontSize, design: .monospaced))
                .textFieldStyle(.plain)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(nsColor: .textBackgroundColor))
                        .shadow(color: .black.opacity(0.06), radius: 1, y: 1)
                )
                .onAppear {
                    inputPath = viewModel.currentPath.path
                }
            } else {
                // 压缩包浏览模式指示
                if viewModel.isBrowsingArchive {
                    archiveBreadcrumb
                }

                BreadcrumbPath(path: viewModel.currentPath.path, onNavigate: { path in
                    viewModel.navigateToPath(path)
                }, onDoubleClick: {
                    inputPath = viewModel.currentPath.path
                    isEditing = true
                })
            }

            Spacer()

            // 搜索框
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                TextField("搜索", text: $searchText)
                    .font(.system(size: AppConstants.pathBarFontSize))
                    .textFieldStyle(.plain)
                    .frame(width: 100)
                    .onChange(of: searchText) { newValue in
                        viewModel.searchQuery = newValue
                    }
                if !searchText.isEmpty {
                    Button(action: {
                        searchText = ""
                        viewModel.searchQuery = ""
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(nsColor: .textBackgroundColor))
                    .shadow(color: .black.opacity(0.04), radius: 1, y: 1)
            )

            // 快捷访问按钮
            Button(action: {
                showQuickAccess.toggle()
            }) {
                Image(systemName: "star.fill")
                    .foregroundColor(.orange)
                    .font(.system(size: 10))
            }
            .buttonStyle(.plain)
            .help("快捷访问")
            .popover(isPresented: $showQuickAccess) {
                QuickAccessMenu(viewModel: viewModel, isPresented: $showQuickAccess)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color(nsColor: AppConstants.pathBarBg))
    }

    // MARK: - 压缩包浏览指示器

    @ViewBuilder
    private var archiveBreadcrumb: some View {
        Button(action: {
            viewModel.navigateUp()
        }) {
            HStack(spacing: 3) {
                Image(systemName: "doc.zipper")
                    .font(.system(size: 9))
                Text(viewModel.archiveName)
                    .font(.system(size: AppConstants.pathBarFontSize))
                    .lineLimit(1)
            }
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.accentColor.opacity(0.75))
            )
        }
        .buttonStyle(.plain)
        .help("点击退出压缩包浏览")
    }
}

// MARK: - 面包屑路径组件

struct BreadcrumbPath: View {
    let path: String
    let onNavigate: (String) -> Void
    let onDoubleClick: () -> Void

    private var segments: [(name: String, fullPath: String)] {
        var result: [(name: String, fullPath: String)] = []
        let components = path.split(separator: "/", omittingEmptySubsequences: false)
        var accumulated = ""

        for (index, component) in components.enumerated() {
            if index == 0 {
                accumulated = "/"
                result.append((name: "/", fullPath: "/"))
            } else if !component.isEmpty {
                accumulated += component + "/"
                result.append((name: String(component), fullPath: String(accumulated.dropLast())))
            }
        }
        return result
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 1) {
                ForEach(segments.indices, id: \.self) { index in
                    breadcrumbSegment(index: index)
                }
            }
        }
        .onTapGesture(count: 2) {
            onDoubleClick()
        }
    }

    @ViewBuilder
    private func breadcrumbSegment(index: Int) -> some View {
        let segment = segments[index]
        let isLast = index == segments.count - 1

        HStack(spacing: 1) {
            if index > 0 {
                Text("/")
                    .font(.system(size: AppConstants.pathBarFontSize))
                    .foregroundColor(Color(nsColor: .separatorColor))
            }

            Button(action: {
                onNavigate(segment.fullPath)
            }) {
                Text(segment.name)
                    .font(.system(size: AppConstants.pathBarFontSize, design: .monospaced))
                    .foregroundColor(isLast ? .primary : .secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 3)
                    .padding(.vertical, 1)
                    .background(
                        RoundedRectangle(cornerRadius: 3)
                            .fill(isLast ? Color.accentColor.opacity(0.08) : Color.clear)
                    )
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - 快捷访问菜单

struct QuickAccessMenu: View {
    @ObservedObject var viewModel: FilePaneViewModel
    @Binding var isPresented: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(AppConstants.quickAccessLocations, id: \.path) { location in
                Button(action: {
                    let expanded = location.path.replacingOccurrences(of: "~", with: URL.userHome.path)
                    viewModel.navigateToPath(expanded)
                    isPresented = false
                }) {
                    HStack(spacing: 8) {
                        Text(location.icon)
                            .font(.system(size: 14))
                        Text(location.label)
                            .font(.system(size: 12))
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .cornerRadius(4)
            }
        }
        .padding(6)
        .frame(width: 180)
    }
}
