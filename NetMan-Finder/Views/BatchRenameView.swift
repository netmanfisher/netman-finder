import SwiftUI
import AppKit

/// 批量重命名窗口
struct BatchRenameView: View {
    let items: [FileItem]
    let directory: URL
    let onRename: ([FileItem: String]) -> Void

    @State private var mode: RenameMode = .findReplace
    @State private var findText = ""
    @State private var replaceText = ""
    @State private var prefix = ""
    @State private var suffix = ""
    @State private var startNumber = 1
    @State private var numberDigits = 1
    @State private var numberSeparator = " "
    @State private var numberPosition: NumberPosition = .prefix
    @State private var pureNumberDigits = 2
    @State private var pureNumberStart = 1
    @State private var caseSensitive = false
    @Environment(\.dismiss) private var dismiss

    enum RenameMode: String, CaseIterable {
        case findReplace = "查找替换"
        case addNumber = "添加序号"
        case pureNumber = "纯序号"
        case addPrefixSuffix = "前缀/后缀"
    }

    enum NumberPosition: String, CaseIterable {
        case prefix = "文件名前"
        case suffix = "文件名后"
    }

    /// 预览重命名结果
    private var previewResults: [(original: String, newName: String, ext: String)] {
        items.map { item in
            let name = item.name
            let ext = item.url.pathExtension
            let baseName = ext.isEmpty ? name : String(name.dropLast(ext.count + 1))

            let newBaseName: String
            switch mode {
            case .findReplace:
                if findText.isEmpty {
                    newBaseName = baseName
                } else if caseSensitive {
                    newBaseName = baseName.replacingOccurrences(of: findText, with: replaceText)
                } else {
                    newBaseName = baseName.replacingOccurrences(
                        of: findText, with: replaceText, options: [.caseInsensitive]
                    )
                }
            case .addNumber:
                let num = String(startNumber + items.firstIndex(where: { $0.id == item.id })!)
                    .leftPad(toLength: numberDigits, withPad: "0")
                let base = baseName
                switch numberPosition {
                case .prefix:
                    newBaseName = num + numberSeparator + base
                case .suffix:
                    newBaseName = base + numberSeparator + num
                }
            case .addPrefixSuffix:
                newBaseName = prefix + baseName + suffix
            case .pureNumber:
                let num = String(pureNumberStart + items.firstIndex(where: { $0.id == item.id })!)
                    .leftPad(toLength: pureNumberDigits, withPad: "0")
                newBaseName = num
            }

            let fullName = ext.isEmpty ? newBaseName : "\(newBaseName).\(ext)"
            return (original: name, newName: fullName, ext: ext)
        }
    }

    private var hasChanges: Bool {
        previewResults.contains { $0.original != $0.newName }
    }

    var body: some View {
        VStack(spacing: 0) {
            // 标题
            HStack {
                Text("批量重命名")
                    .font(.system(size: 15, weight: .semibold))
                Text("(\(items.count) 个文件)")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                Spacer()
                Button("取消") { dismiss() }
                    .buttonStyle(.plain)
                    .foregroundColor(.secondary)
            }
            .padding(16)

            Divider()

            // 模式选择
            HStack(spacing: 12) {
                ForEach(RenameMode.allCases, id: \.self) { m in
                    Button(action: { mode = m }) {
                        Text(m.rawValue)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(mode == m ? .white : .primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(mode == m ? Color.accentColor : Color(nsColor: .controlColor))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 12)

            // 模式参数
            modePanel
                .padding(.horizontal, 16)

            Divider()
                .padding(.vertical, 8)

            // 预览列表
            VStack(alignment: .leading, spacing: 6) {
                Text("预览")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 16)

                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(previewResults.indices, id: \.self) { index in
                            let result = previewResults[index]
                            HStack(spacing: 8) {
                                Text(result.original)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundColor(result.original != result.newName ? .secondary : .primary)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .trailing)

                                Image(systemName: "arrow.right")
                                    .font(.system(size: 10))
                                    .foregroundColor(result.original != result.newName ? .accentColor : .secondary)

                                Text(result.newName)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundColor(result.original != result.newName ? .accentColor : .primary)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.vertical, 2)
                            .padding(.horizontal, 12)
                            .background(
                                result.original != result.newName
                                    ? Color.accentColor.opacity(0.05)
                                    : Color.clear
                            )
                            .cornerRadius(3)
                        }
                    }
                    .padding(.horizontal, 8)
                }
                .border(Color(nsColor: .separatorColor), width: 1)
                .cornerRadius(4)
                .padding(.horizontal, 16)
            }

            Divider()
                .padding(.top, 8)

            // 底部按钮
            HStack {
                Spacer()
                Button("重命名") {
                    performRename()
                }
                .buttonStyle(.borderedProminent)
                .disabled(!hasChanges)
            }
            .padding(16)
        }
        .frame(width: 560, height: 480)
    }

    // MARK: - 模式面板

    @ViewBuilder
    private var modePanel: some View {
        switch mode {
        case .findReplace:
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Text("查找:")
                        .font(.system(size: 12))
                        .frame(width: 50, alignment: .trailing)
                    TextField("查找文本", text: $findText)
                        .textFieldStyle(.roundedBorder)
                }
                HStack(spacing: 12) {
                    Text("替换为:")
                        .font(.system(size: 12))
                        .frame(width: 50, alignment: .trailing)
                    TextField("替换文本", text: $replaceText)
                        .textFieldStyle(.roundedBorder)
                }
                HStack(spacing: 12) {
                    Spacer().frame(width: 62)
                    Toggle("区分大小写", isOn: $caseSensitive)
                        .font(.system(size: 12))
                        .toggleStyle(.checkbox)
                }
            }

        case .addNumber:
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Text("起始序号:")
                        .font(.system(size: 12))
                        .frame(width: 65, alignment: .trailing)
                    TextField("", value: $startNumber, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 60)
                    Text("位数:")
                        .font(.system(size: 12))
                    Picker("", selection: $numberDigits) {
                        Text("1").tag(1)
                        Text("2").tag(2)
                        Text("3").tag(3)
                        Text("4").tag(4)
                    }
                    .frame(width: 50)
                    Text("分隔符:")
                        .font(.system(size: 12))
                    TextField("", text: $numberSeparator)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 40)
                }
                HStack(spacing: 12) {
                    Text("位置:")
                        .font(.system(size: 12))
                        .frame(width: 65, alignment: .trailing)
                    Picker("", selection: $numberPosition) {
                        ForEach(NumberPosition.allCases, id: \.self) { pos in
                            Text(pos.rawValue).tag(pos)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 180)
                }
            }

        case .addPrefixSuffix:
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Text("前缀:")
                        .font(.system(size: 12))
                        .frame(width: 50, alignment: .trailing)
                    TextField("添加到文件名前", text: $prefix)
                        .textFieldStyle(.roundedBorder)
                }
                HStack(spacing: 12) {
                    Text("后缀:")
                        .font(.system(size: 12))
                        .frame(width: 50, alignment: .trailing)
                    TextField("添加到扩展名前", text: $suffix)
                        .textFieldStyle(.roundedBorder)
                }
            }

        case .pureNumber:
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Text("起始序号:")
                        .font(.system(size: 12))
                        .frame(width: 65, alignment: .trailing)
                    TextField("", value: $pureNumberStart, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 60)
                    Text("位数:")
                        .font(.system(size: 12))
                    Picker("", selection: $pureNumberDigits) {
                        Text("1").tag(1)
                        Text("2").tag(2)
                        Text("3").tag(3)
                        Text("4").tag(4)
                    }
                    .frame(width: 50)
                }
                Text("文件名将替换为纯序号，保留原始扩展名")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - 执行重命名

    private func performRename() {
        var renames: [FileItem: String] = [:]
        for (index, item) in items.enumerated() {
            let result = previewResults[index]
            if result.original != result.newName {
                renames[item] = result.newName
            }
        }
        onRename(renames)
        dismiss()
    }
}

// MARK: - String Padding

private extension String {
    func leftPad(toLength: Int, withPad: String) -> String {
        let padCount = toLength - self.count
        if padCount <= 0 { return self }
        return String(repeating: withPad, count: padCount) + self
    }
}
