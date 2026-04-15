import SwiftUI

/// 地址栏：面包屑导航 + 手动输入 + 快捷访问菜单
struct PathBarView: View {
    @ObservedObject var viewModel: FilePaneViewModel
    @State private var isEditing = false
    @State private var inputPath = ""
    @State private var showQuickAccess = false

    var body: some View {
        HStack(spacing: 6) {
            // 返回上级按钮
            Button(action: {
                viewModel.navigateUp()
            }) {
                Image(systemName: "chevron.up")
                    .font(.system(size: 12, weight: .medium))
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
                .background(Color(nsColor: .textBackgroundColor))
                .cornerRadius(4)
                .onAppear {
                    inputPath = viewModel.currentPath.path
                }
            } else {
                // 面包屑导航
                BreadcrumbPath(path: viewModel.currentPath.path, onNavigate: { path in
                    viewModel.navigateToPath(path)
                }, onDoubleClick: {
                    inputPath = viewModel.currentPath.path
                    isEditing = true
                })
            }

            Spacer()

            // 快捷访问按钮
            Button(action: {
                showQuickAccess.toggle()
            }) {
                Image(systemName: "star.fill")
                    .foregroundColor(.yellow)
                    .font(.system(size: 12))
            }
            .buttonStyle(.plain)
            .help("快捷访问")
            .popover(isPresented: $showQuickAccess) {
                QuickAccessMenu(viewModel: viewModel, isPresented: $showQuickAccess)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(nsColor: AppConstants.pathBarBg))
    }
}

// MARK: - 面包屑路径组件

struct BreadcrumbPath: View {
    let path: String
    let onNavigate: (String) -> Void
    let onDoubleClick: () -> Void

    /// 将路径拆分为可点击的段落
    private var segments: [(name: String, fullPath: String)] {
        var result: [(name: String, fullPath: String)] = []
        let components = path.split(separator: "/", omittingEmptySubsequences: false)
        var accumulated = ""

        for (index, component) in components.enumerated() {
            if index == 0 {
                // 第一个是根目录 "/"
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
            HStack(spacing: 2) {
                ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                    if index > 0 {
                        Text("/")
                            .font(.system(size: AppConstants.pathBarFontSize, weight: .regular))
                            .foregroundColor(.secondary)
                    }

                    Button(action: {
                        onNavigate(segment.fullPath)
                    }) {
                        Text(segment.name)
                            .font(.system(size: AppConstants.pathBarFontSize, design: .monospaced))
                            .foregroundColor(index == segments.count - 1 ? .primary : .blue)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .onTapGesture(count: 2) {
            onDoubleClick()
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
                            .font(.system(size: 13))
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.primary.opacity(0.05))
                )
            }
        }
        .padding(8)
        .frame(width: 200)
    }
}
