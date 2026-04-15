import SwiftUI
import AppKit

struct TabBarView: View {
    @ObservedObject var tabManager: PaneTabManager

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 1) {
                ForEach(tabManager.tabs.indices, id: \.self) { index in
                    tabItem(for: index)
                }

                // 新建标签按钮
                Button(action: {
                    tabManager.addTab()
                }) {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("新建标签页 (⌘T)")
            }
            .padding(.horizontal, 4)
        }
        .frame(height: 28)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    @ViewBuilder
    private func tabItem(for index: Int) -> some View {
        let isActive = tabManager.activeTabIndex == index
        let vm = tabManager.tabs[index]
        let folderName = vm.currentPath.path == "/" ? "/" : vm.currentPath.lastPathComponent

        HStack(spacing: 4) {
            // 文件夹图标
            let icon = {
                let img = NSWorkspace.shared.icon(forFile: vm.currentPath.path)
                img.size = NSSize(width: 14, height: 14)
                return img
            }()
            Image(nsImage: icon)
                .frame(width: 14, height: 14)

            Text(folderName)
                .font(.system(size: 11))
                .lineLimit(1)
                .foregroundColor(isActive ? .primary : .secondary)

            if tabManager.tabs.count > 1 {
                Button(action: {
                    tabManager.closeTab(index: index)
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 7, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(width: 14, height: 14)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            isActive
                ? Color(nsColor: .windowBackgroundColor)
                : Color.clear
        )
        .cornerRadius(4)
        .contentShape(Rectangle())
        .onTapGesture {
            tabManager.selectTab(index: index)
        }
        .contextMenu {
            Button("关闭标签页") {
                tabManager.closeTab(index: index)
            }
            .disabled(tabManager.tabs.count <= 1)

            Button("复制标签页") {
                tabManager.duplicateTab(index: index)
            }

            Divider()

            Button("新建标签页") {
                tabManager.addTab()
            }
        }
    }
}
