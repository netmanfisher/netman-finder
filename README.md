# NetMan-Finder

一款 macOS 原生四窗格文件管理器，使用 Swift + SwiftUI + AppKit 开发。

支持 Intel (x86_64) 和 Apple Silicon (arm64) 双架构。

## 功能特性

### 四窗格布局
- 四个独立文件浏览窗格，可同时查看不同目录
- 可拖拽分隔线调整各窗格大小
- 点击窗格自动激活，边框高亮显示当前激活窗格
- 位置和大小自动保存，下次打开恢复

### 标签页
- 每个窗格支持多标签页（点击 `+` 新建）
- `Cmd+T` 新建标签页，`Cmd+W` 关闭标签页
- 右键标签页可复制、关闭
- 标签页状态自动保存

### 文件浏览与导航
- 面包屑路径导航，点击任意层级快速跳转
- 双击路径栏可手动输入路径
- `Backspace` 返回上级目录
- 左侧收藏夹快捷导航（支持自定义添加）
- 文件系统实时监控，外部修改自动刷新

### 搜索与过滤
- 路径栏内置搜索框，实时过滤当前目录文件
- 支持模糊匹配

### 排序
- 支持按名称、大小、日期、种类排序
- 默认按种类（文件扩展名）分组
- 点击列头切换排序方式

### 文件操作
- 拖拽移动/复制文件（跨卷自动选择复制或移动）
- `Cmd+C` / `Cmd+V` 复制粘贴文件
- `Cmd+A` 全选文件
- 右键菜单：打开、移至废纸篓、隔空投送、拷贝、粘贴、复制路径
- 新建文件夹（`Cmd+N`）
- 重命名
- 批量重命名（支持四种模式）：
  - 查找替换
  - 添加序号
  - 纯序号重命名
  - 添加前缀/后缀

### 压缩包浏览
- 双击 zip/tar/gz/bz2/xz 等压缩包直接进入浏览
- 右键菜单"浏览压缩包"选项
- 路径栏显示蓝色压缩包标签，点击退出浏览
- 支持格式：zip, tar, tar.gz, tar.bz2, tar.xz, gz, tgz, bz2, xz

### 快速预览
- `Space` 空格键快速预览文件
- 支持图片（JPG/PNG/GIF/SVG 等）
- 支持视频/音频播放
- 支持 PDF 完整浏览（翻页、缩放）
- 支持 Excel、PPT 文档预览
- 支持 Word 文档预览（文字 + 图片）
- 预览窗口支持上下键切换文件
- 按 `ESC` 或 `Space` 关闭预览

### 侧边栏
- 收藏夹快速导航（可自定义添加/删除）
- 预览面板显示选中文件信息

### 主题
- 支持浅色/深色主题切换
- 多种配色方案

### 快捷键

| 快捷键 | 功能 |
|--------|------|
| `Space` | 快速预览文件 |
| `Backspace` | 返回上级目录 |
| `↑` / `↓` | 切换选中文件 |
| `Cmd+T` | 新建标签页 |
| `Cmd+W` | 关闭标签页 |
| `Cmd+N` | 新建文件夹 |
| `Cmd+A` | 全选文件 |
| `Cmd+C` | 拷贝文件 |
| `Cmd+V` | 粘贴文件 |
| `Cmd+Shift+.` | 显示/隐藏文件 |

## 系统要求

- macOS 14.0 (Sonoma) 及以上
- 支持 Intel (x86_64) 和 Apple Silicon (arm64)

## 安装

### 方式一：下载编译好的应用（推荐）

1. 前往 [Releases](../../releases) 页面下载最新版 `NetMan-Finder.zip`
2. 解压后得到 `NetMan-Finder.app`
3. 将应用拖入「应用程序」文件夹
4. 首次打开时，右键点击应用 → 选择「打开」（macOS 安全验证）

### 方式二：从源码编译

#### 前置条件

- macOS 14.0+
- Xcode 15.0+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)（用于生成 Xcode 项目文件）

#### 编译步骤

```bash
# 1. 克隆仓库
git clone https://github.com/netmanfisher/netman-finder.git
cd NetMan-Finder

# 2. 安装 XcodeGen（如果还没安装）
brew install xcodegen

# 3. 生成 Xcode 项目
xcodegen generate

# 4. 编译 Release 版本（Universal Binary，同时支持 Intel 和 Apple Silicon）
xcodebuild -project NetMan-Finder.xcodeproj \
  -scheme NetMan-Finder \
  -configuration Release \
  -arch x86_64 -arch arm64 \
  ONLY_ACTIVE_ARCH=NO \
  build

# 5. 编译完成后，应用位于：
open ~/Library/Developer/Xcode/DerivedData/NetMan-Finder-*/Build/Products/Release/
```

或者直接用 Xcode 打开：

```bash
# 生成项目后
open NetMan-Finder.xcodeproj
# 在 Xcode 中按 Cmd+B 编译，Cmd+R 运行
```

## 开发调试

```bash
# 生成 Xcode 项目
xcodegen generate

# Debug 模式编译
xcodebuild -project NetMan-Finder.xcodeproj \
  -scheme NetMan-Finder \
  -configuration Debug \
  build

# 用 Xcode 打开进行调试
open NetMan-Finder.xcodeproj
```

### 项目结构

```
NetMan-Finder/
├── Models/
│   └── FileItem.swift          # 文件数据模型
├── ViewModels/
│   ├── FilePaneViewModel.swift # 文件窗格视图模型
│   └── PaneTabManager.swift    # 标签页管理器
├── Views/
│   ├── MainWindowView.swift    # 主窗口布局
│   ├── FilePaneView.swift      # 文件窗格视图
│   ├── FileTableView.swift     # 文件列表（NSTableView）
│   ├── TabBarView.swift        # 标签栏
│   ├── PathBarView.swift       # 路径栏 + 搜索
│   ├── ToolbarView.swift       # 工具栏
│   ├── SidebarView.swift       # 侧边栏（收藏）
│   ├── PreviewPanelView.swift  # 预览面板
│   ├── IconGridView.swift      # 图标视图
│   ├── BatchRenameView.swift   # 批量重命名
│   └── QuickLookWindow.swift   # 快速预览窗口
├── Services/
│   ├── FileService.swift       # 文件操作服务
│   └── ArchiveService.swift    # 压缩包浏览服务
├── Utils/
│   ├── Constants.swift         # 常量配置
│   └── Extensions.swift        # 扩展方法
└── NetMan-FinderApp.swift      # 应用入口
```

## 打包发布

```bash
# 编译 Universal Binary
xcodebuild -project NetMan-Finder.xcodeproj \
  -scheme NetMan-Finder \
  -configuration Release \
  -arch x86_64 -arch arm64 \
  ONLY_ACTIVE_ARCH=NO \
  build

# 找到编译产物
APP_PATH=$(find ~/Library/Developer/Xcode/DerivedData/NetMan-Finder-*/Build/Products/Release -name "NetMan-Finder.app" -maxdepth 1 | head -1)
echo $APP_PATH

# 打包为 zip
cd "$(dirname $APP_PATH)"
zip -r ~/Desktop/NetMan-Finder.zip NetMan-Finder.app
```

## License

MIT License
