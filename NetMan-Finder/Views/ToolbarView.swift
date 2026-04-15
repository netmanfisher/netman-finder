import SwiftUI

/// 顶部工具栏：视图模式 + 排序 + 新建文件夹 + 主题
struct ToolbarView: View {
    @Binding var viewMode: ViewMode
    @Binding var sortField: SortField
    @Binding var sortAscending: Bool
    @Binding var theme: AppTheme
    let onNewFolder: () -> Void
    let onToggleHidden: () -> Void

    enum ViewMode: String, CaseIterable {
        case list = "列表"
        case icon = "图标"

        var systemImage: String {
            switch self {
            case .list: return "list.bullet"
            case .icon: return "square.grid.2x2"
            }
        }
    }

    enum SortField: String, CaseIterable {
        case name = "名称"
        case kind = "种类"
        case size = "大小"
        case date = "修改日期"
    }

    var body: some View {
        HStack(spacing: 16) {
            // 视图模式切换
            HStack(spacing: 1) {
                ForEach(ViewMode.allCases, id: \.self) { mode in
                    Button(action: { viewMode = mode }) {
                        Image(systemName: mode.systemImage)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(viewMode == mode ? .white : .secondary)
                            .frame(width: 26, height: 22)
                            .background(
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(viewMode == mode ? Color.accentColor : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(mode.rawValue)
                }
            }

            // 排序
            Menu {
                ForEach(SortField.allCases, id: \.self) { field in
                    Button(action: {
                        if sortField == field {
                            sortAscending.toggle()
                        } else {
                            sortField = field
                            sortAscending = true
                        }
                    }) {
                        HStack {
                            Text(field.rawValue)
                            if sortField == field {
                                Image(systemName: sortAscending ? "chevron.up" : "chevron.down")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 10, weight: .medium))
                    Text("排序")
                        .font(.system(size: 11))
                }
                .foregroundColor(.secondary)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Divider().frame(height: 14)

            // 新建文件夹
            Button(action: onNewFolder) {
                HStack(spacing: 4) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 11, weight: .medium))
                    Text("新建")
                        .font(.system(size: 11))
                }
                .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .help("新建文件夹 (⌘N)")

            Divider().frame(height: 14)

            // 主题选择
            Menu {
                ForEach(AppTheme.allCases, id: \.self) { t in
                    Button(action: { theme = t }) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(t.swatchColor)
                                .frame(width: 10, height: 10)
                                .overlay(Circle().stroke(Color.secondary.opacity(0.4), lineWidth: 0.5))
                            Text(t.rawValue)
                            if theme == t {
                                Spacer()
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Circle()
                    .fill(theme.swatchColor)
                    .frame(width: 14, height: 14)
                    .overlay(
                        Circle()
                            .stroke(Color.secondary.opacity(0.5), lineWidth: 0.5)
                    )
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("切换主题")

            Spacer()

            // 显示隐藏文件
            Button(action: onToggleHidden) {
                Image(systemName: "eye")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .help("显示隐藏文件 (⌘⇧.)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
