<div align="center">

<img src="Assets/AppIcon-1024.png" width="112" height="112" alt="老陈封面 App Icon" />

# 老陈封面 · laochen-cover

**为视频创作者打造的原生 macOS 多比例封面工作台**

输入一句视频主题 → 自动提炼主副标题 → 生成最左母版 → 光束扫过无损延展全平台画幅

[![macOS 14+](https://img.shields.io/badge/macOS-14.0%2B-0B0E13?style=flat-square&logo=apple&logoColor=FFC857)](https://www.apple.com/macos/)
[![Swift 5.10](https://img.shields.io/badge/Swift-5.10%20%7C%20SwiftUI-0B0E13?style=flat-square&logo=swift&logoColor=FFC857)](https://swift.org)
[![Universal](https://img.shields.io/badge/Arch-Apple%20Silicon%20%2B%20Intel-0B0E13?style=flat-square)](https://github.com/FlashingChen/laochen-cover/releases)
[![Release](https://img.shields.io/github/v/release/FlashingChen/laochen-cover?style=flat-square&color=FFC857&labelColor=0B0E13)](https://github.com/FlashingChen/laochen-cover/releases)

[功能亮点](#-功能亮点) · [工作流](#-工作流) · [画幅矩阵](#-支持的画幅与分辨率矩阵) · [安装与构建](#-安装与构建) · [接口配置](#-首次配置) · [项目结构](#-项目结构)

</div>

---

## ✨ 功能亮点

> **暗房影院视觉系统（Darkroom Theater）**：以 `#0B0E13` 深邃黑幕衬托高对比封面成片，用 **UI 自身几何与动效说话**，去掉多余文字说明。

- **无限右延的多比例画布**
  - 默认提供 `4:3` + `3:4`，点击舞台最右侧虚线框 **`+`** 可**无限向右追加槽位**，并自动记忆你的画布布局。
  - 每个槽位顶部配备 **「比例几何缩略框 + 下拉菜单」**，支持在 `4:3`、`3:4`、`16:9`、`9:16`、`1:1`、`3:2`、`2:3` 之间自由切换。
- **母版优先 + 光束扫过并发延展**
  - 默认只消耗 1 次生图额度生成**最左母版**，避免标题或构图不满意时的额度浪费。
  - 母版就绪后，点击 **「继续生成其他」**，金蓝能量光束扫过其余空槽位并**并发延展**；也可直接单击右侧任意空槽位，光束精准定位并生成单张。
  - 所有延展图统一以最左母版为参考图进行构图延展，保留人物神态、手势与 3D 立体字，拒绝拉伸变形与暴力裁切。
- **一镜到底的丝滑物理动效**
  - **原位 Hero 放大灯箱**：点击任意封面卡片，画面从画布原位一镜放大至全屏影院灯箱，按下 `Esc` 或点击遮罩原位缩回。
  - **连续弹簧形变**：切换画幅比例、增删槽位、顶部导航胶囊与底部胶片激活环均采用弹簧物理过渡。
- **智能拆标题 & 人物底图库**
  - 接入任意 OpenAI 兼容的 `/chat/completions` 接口，提炼高冲击力、零重复的主/副标题（支持在舞台微调后直接重抽）。
  - 支持多张人物参考底图预设、默认标星、窗口拖拽临时换图，或切换为纯文生图。
- **完全本地优先（Local-First）**
  - 无任何云端后端与账号体系，所有 API Key、底图、提示词预设与历史档案均保存在本机。

---

## 🎬 工作流

```mermaid
flowchart LR
    A["💡 输入视频主题"] --> B["🧠 文本模型拆主/副标题"]
    B --> C["🎨 生成最左母版<br/>(人物底图 + {{aspect_ratio}})"]
    C --> D{"⚡ 光束延展"}
    D -->|"继续生成其他"| E["✨ 并发延展右侧全部画幅"]
    D -->|"单击单个槽位"| F["🎯 定向生成指定画幅"]
    E --> G["📦 一键按画幅命名导出"]
    F --> G
```

1. **配置底图与风格**：在「底图与预设」拖入人物照片设为默认，按需微调提示词模板。
2. **生成最左母版**：回到「创作台」输入视频主题，按回车或点击主按钮先出最左母版；可在标题条微调主/副标题后重抽。
3. **扫过延展其他比例**：在画布右侧用下拉框选好想要的各平台比例（或点 `+` 继续添加），点击母版右下角「继续生成其他」，或直接点选单个目标框。
4. **查看与导出**：点击任意封面原位放大检查细节，满意后点「导出全部」，按 `<主题>_<比例>.png` 批量输出并自动定位到 Finder。

---

## 📐 支持的画幅与分辨率矩阵

在「API 配置」中只需选择一个全局画质档位（`1K` / `1.5K` / `2K`），系统会自动为 7 种画幅换算对应像素尺寸：

| 比例 | 典型用途 | 1K（默认） | 1.5K | 2K |
| :---: | --- | :---: | :---: | :---: |
| **4:3** | B 站 / 西瓜横版封面 | `1152 × 864` | `1792 × 1344` | `2304 × 1728` |
| **3:4** | 小红书 / 抖音竖版封面 | `864 × 1152` | `1344 × 1792` | `1728 × 2304` |
| **16:9** | YouTube / 横屏宽幅 | `1280 × 720` | `1920 × 1080` | `2560 × 1440` |
| **9:16** | 抖音 / Reels / Shorts 全屏 | `720 × 1280` | `1080 × 1920` | `1440 × 2560` |
| **1:1** | 播客 / 方形信息流 | `1024 × 1024` | `1536 × 1536` | `2048 × 2048` |
| **3:2** | 相机横幅 / 专题头图 | `1248 × 832` | `1872 × 1248` | `2496 × 1664` |
| **2:3** | 竖版海报 / 信息流 | `832 × 1248` | `1248 × 1872` | `1664 × 2496` |

---

## 📦 安装与构建

### 方式一：直接下载 Release（推荐）

前往 [GitHub Releases](https://github.com/FlashingChen/laochen-cover/releases) 下载最新的 `laochen-cover-v*-macos-universal.zip`（支持 Apple Silicon 与 Intel Mac，需 **macOS 14.0+**）。

解压后将 `老陈封面.app` 拖入「应用程序」。由于当前为 ad-hoc 本地签名、未经 Apple 公证，首次打开如遇 Gatekeeper 拦截，可右键点击应用选择「打开」，或执行：

```bash
xattr -dr com.apple.quarantine /Applications/laochen-cover.app
```

### 方式二：从源码编译运行

要求 **macOS 14+** 与 **Swift 5.10+**（Xcode 15.3+）：

```bash
git clone https://github.com/FlashingChen/laochen-cover.git
cd laochen-cover

# 1. 直接构建并运行
swift run -c release

# 2. 或打包为独立 .app（添加 UNIVERSAL=1 可打出通用二进制）
./build_app.sh
open dist/laochen-cover.app
```

---

## ⚙️ 首次配置

打开顶部「API 配置」，分别配置以下两组独立接口并点击「测试连接」：

### 1. 文本大模型（拆主副标题）

| 配置项 | 默认值 | 说明 |
| --- | --- | --- |
| Base URL | `https://api.openai.com/v1` | 兼容 OpenAI `/chat/completions` 接口 |
| Model | `gpt-4o-mini` | 任意文本/推理模型（自动剥离 `<think>` 与代码块） |
| Temperature | `0.7` | 控制标题创意发散度 |

> 也可以关闭「生成前自动拆分主副标题」，直接把主题作为主标题送入生图。

### 2. 生图模型（母版与多比例延展）

| 配置项 | 默认值 | 说明 |
| --- | --- | --- |
| Base URL | `https://ark.cn-beijing.volces.com/api/v3` | 火山方舟 Ark 或兼容 `/images/generations` 接口 |
| Model ID | `doubao-seedream-5-5-261028` | 支持图生图参考的生图模型 |
| 画质档位 | `1K`（默认） | 可选 `1K` / `1.5K` / `2K` |
| 水印 | 关闭（`watermark = false`） | 自动传入请求体 |

### 提示词模板占位符

在「底图与预设 → 提示词预设库」中可自定义多套风格模板，支持以下动态占位符：

- `{{topic}}`：输入的视频主题
- `{{main_title}}` / `{{sub_title}}`：主标题 / 副标题
- `{{aspect_ratio}}`：当前目标画幅比例（如 `4:3`、`16:9`、`9:16`）
- `{{source_ratio}}`：延展时参考的最左母版比例

---

## 🗂️ 本地数据与项目结构

所有运行数据保存在 `~/Library/Application Support/laochen-cover/`（自动兼容旧版 `CoverStudio/` 目录）：

```text
laochen-cover/
├── config.json            # API 配置、画质档位、记忆的画布比例列表、默认导出路径
├── image_presets.json     # 人物参考底图索引
├── prompt_presets.json    # 提示词预设（自动兼容迁移旧版 4:3 / 3:4 预设）
├── history.json           # 生成记录索引（含各槽位画幅与提示词）
├── ReferenceImages/       # 本地归一化后的人物底图
└── History/<UUID>/        # 每次生成的各比例封面 PNG
```

仓库代码结构：

```text
.
├── .github/workflows/release.yml         # 打 v* Tag 自动构建 Universal .app 并发布 GitHub Release
├── Package.swift                         # SwiftPM 清单（macOS 14+，Swift 5.10）
├── build_app.sh                          # Release 编译、Info.plist 注入与 ad-hoc 签名脚本
├── Assets/                               # 应用图标（AppIcon-1024.png / AppIcon.icns）
├── PRODUCT.md                            # 产品定位与约束
├── DESIGN.md                             # Darkroom Theater 设计系统规范
└── Sources/CoverStudio/
    ├── CoverStudioApp.swift              # 应用入口与窗口配置
    ├── Models/AppModels.swift            # 画幅枚举、清晰度矩阵、配置/预设/历史模型与迁移
    ├── Services/
    │   ├── TextLLMService.swift          # OpenAI 兼容文本拆标题与 JSON 容错解析
    │   ├── ImageGenService.swift         # 生图请求、URL 自动补全与连接测试
    │   └── StorageService.swift          # 本地持久化与图片归一化/Data URI 编码
    ├── ViewModels/StudioViewModel.swift  # 多槽位状态、光束并发延展与导出逻辑
    ├── Theme/Theme.swift                 # 暗色色板、比例缩略控件与弹簧动效 Token
    └── Views/                            # 主窗口（含 Hero 灯箱）、创作台、预设库、历史档案、API 配置
```

---

## 🤖 自动发版（GitHub Release）

本仓库已配置 [release.yml](.github/workflows/release.yml)：只要推送符合 `v*` 规则的 Git Tag（例如 `git tag v1.0.0 && git push origin v1.0.0`），GitHub Actions 会自动在 `macos-15` 上构建 Universal（`arm64` + `x86_64`）版本的 `laochen-cover.app`，生成 `.zip` 与 `.sha256` 校验文件并发布到 GitHub Releases。
