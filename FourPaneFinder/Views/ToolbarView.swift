import SwiftUI

/// 顶部工具栏：视图模式 + 排序 + 新建文件夹
struct ToolbarView: View {
    @Binding var viewMode: ViewMode
    @Binding var sortField: SortField
    @Binding var sortAscending: Bool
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
        HStack(spacing: 12) {
            // 视图模式
            HStack(spacing: 2) {
                ForEach(ViewMode.allCases, id: \.self) { mode in
                    Button(action: { viewMode = mode }) {
                        Image(systemName: mode.systemImage)
                            .font(.system(size: 12))
                            .frame(width: 28, height: 24)
                            .background(viewMode == mode ? Color.accentColor.opacity(0.15) : Color.clear)
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                    .help(mode.rawValue)
                }
            }

            Divider().frame(height: 16)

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
                        .font(.system(size: 11))
                    Text("排序")
                        .font(.system(size: 12))
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Divider().frame(height: 16)

            // 新建文件夹
            Button(action: onNewFolder) {
                HStack(spacing: 4) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 12))
                    Text("新建文件夹")
                        .font(.system(size: 12))
                }
            }
            .buttonStyle(.plain)
            .help("新建文件夹 (⌘N)")

            Spacer()

            // 显示隐藏文件
            Button(action: onToggleHidden) {
                Image(systemName: "eye")
                    .font(.system(size: 12))
            }
            .buttonStyle(.plain)
            .help("显示隐藏文件 (⌘⇧.)")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(nsColor: .controlBackgroundColor))
    }
}
