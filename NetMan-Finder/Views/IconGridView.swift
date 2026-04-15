import SwiftUI
import AppKit

/// 图标视图：网格布局，大图标 + 文件名
struct IconGridView: View {
    let items: [FileItem]
    @Binding var selectedIndex: Int?
    @Binding var selectedItem: FileItem?
    let onDoubleClick: (FileItem) -> Void
    let onFocus: () -> Void
    @ObservedObject var viewModel: FilePaneViewModel

    private let columns = [
        GridItem(.adaptive(minimum: 80, maximum: 100), spacing: 6)
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    iconCard(item: item, index: index)
                }
            }
            .padding(8)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .onTapGesture { onFocus() }
    }

    @ViewBuilder
    private func iconCard(item: FileItem, index: Int) -> some View {
        VStack(spacing: 4) {
            let icon = {
                let img = NSWorkspace.shared.icon(forFile: item.url.path)
                img.size = NSSize(width: 48, height: 48)
                return img
            }()
            Image(nsImage: icon)
                .frame(width: 48, height: 48)

            Text(item.name)
                .font(.system(size: 11))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 90)
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(selectedIndex == index ? Color.accentColor.opacity(0.15) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(selectedIndex == index ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            selectedIndex = index
            selectedItem = item
            onFocus()
        }
        .onTapGesture(count: 2) {
            selectedIndex = index
            selectedItem = item
            onDoubleClick(item)
        }
    }
}
