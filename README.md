# 老陈封面（laochen-cover）

本地 macOS 封面创作工作台：输入一句视频主题，自动拆出主副标题，先生成 4:3 横版封面，再以它为参考图无损延展成 3:4 竖版，得到成套、风格一致的视频封面。

面向需要同时维护横版与竖版封面的个人创作者（抖音 / B 站 / 小红书 / 视频号）。所有 API 配置、人物底图、提示词模板和生成记录都保存在本机，不经过任何自建服务端。

## 功能

- **主题拆标题**：接入任意 OpenAI 兼容的 `chat/completions` 接口，用内置策划提示词拆出不重复、适合大字排版的主标题和副标题；也可以关闭拆标题，直接用主题出图。
- **4:3 横版母版**：默认使用火山方舟 Seedream 5.5（`doubao-seedream-5-5-261028`），1K 分辨率 `1152 × 864`，默认关闭 AI 水印。
- **3:4 竖版延展**：把已生成的 4:3 图作为参考图重新构图，通过上下延展背景完成竖版，而不是裁剪或拉伸。可手动确认后执行，也可开启「连跑 3:4」一次出齐两张。
- **人物底图预设**：保存多张人物参考照，支持拖拽导入、设为默认、重命名、删除。也支持临时拖入一张照片，或完全不用底图（纯文生图）。
- **提示词预设**：多套「标题拆分提示词 + 4:3 模板 + 3:4 模板」，可复制、编辑、设为默认。模板支持 `{{topic}}`、`{{main_title}}`、`{{sub_title}}` 三个占位符。
- **历史记录**：本地归档、按主题或标题搜索、并排预览、查看本次实际使用的提示词、载入舞台后从历史 4:3 重抽 3:4、单张另存、成对一键导出。
- **配置自检**：文本模型与生图接口各自提供连接测试，顶部状态徽章实时显示是否已配置。

## 环境要求

- macOS 14 (Sonoma) 或更高版本
- Swift 5.10+（Xcode 15.3+ 或 Command Line Tools）
- 一个 OpenAI 兼容的文本模型接口，以及一个兼容 `images/generations` 的生图接口（默认火山方舟）

## 构建与运行

```bash
# 直接运行（release）
swift run -c release

# 或打包成 .app（对外显示为「老陈封面」）
./build_app.sh
open dist/laochen-cover.app
```

`build_app.sh` 会执行 release 构建、生成 `dist/laochen-cover.app` 的 `Info.plist` 与本地化显示名（`老陈封面`），并用 ad-hoc 签名（`codesign --sign -`）签好整个 bundle。它没有做公证；拷贝到其他 Mac 后如果被 Gatekeeper 拦截，右键选择「打开」，或执行：

```bash
xattr -dr com.apple.quarantine dist/laochen-cover.app
```

## 首次配置

打开「API 配置」页，分别填写两组接口并点「测试连接」。

### 文本模型（用于拆主副标题）

| 字段 | 默认值 |
| --- | --- |
| Base URL | `https://api.openai.com/v1` |
| Model | `gpt-4o-mini` |
| Temperature | `0.7` |

请求遵循 OpenAI Chat Completions 格式，`messages` 为 `system`（标题策划提示词）+ `user`（`视频主题：…`），并要求模型返回 `{"main_title": "...", "sub_title": "..."}`。模型若带上 `<think>` 推理块、Markdown 代码块或多余说明，客户端会自动剥离后再解析，解析失败时退化为按行取标题。

### 生图模型

| 字段 | 默认值 |
| --- | --- |
| Base URL | `https://ark.cn-beijing.volces.com/api/v3` |
| Model ID | `doubao-seedream-5-5-261028` |
| 4:3 尺寸 | `1152x864`（1K，可选 1.5K `1792x1344`、2K `2304x1728`） |
| 3:4 尺寸 | `864x1152`（1K，可选 1.5K `1344x1792`、2K `1728x2304`） |
| 水印 | 关闭（`watermark = false`） |

请求体包含 `model`、`prompt`、`size`、`watermark`、`response_format: "b64_json"`；有参考图时额外带上 `image`（data URI）。返回结果读取 `data[0].b64_json`，若接口只返回 `data[0].url` 则会自动下载。

**Base URL 补全规则**：地址没有 path 时，文本接口补 `/v1/chat/completions`、生图接口补 `/api/v3/images/generations`；地址已有 path 时只补 `/chat/completions` 或 `/images/generations`；已经填到完整端点则原样使用。「测试连接」会请求对应的 `/models`（生图）或发一条极短的 chat 请求（文本）。

配置页里还可以设置默认导出目录，以及「启动时默认开启连跑 3:4」。

## 使用流程

1. **底图与预设**：拖入或选择一张人物照片存为底图，在「提示词预设」里检查或调整三套提示词。
2. **创作台**：确认浮在顶部的底图与风格预设，输入视频主题，按回车或点「生成 4:3」。
3. **检查横版**：流水线会先拆标题、再出 4:3。若不满意，可直接改主/副标题后点「按当前标题重抽」，或直接点「基于此图生成 3:4」。
4. **出竖版**：生成完成后左右两张按等高并排展示，可单独「重抽 3:4」或「另存为」。
5. **导出**：在「历史记录」里搜索并选中一条记录，点「一键导出」，两张图按 `主题_4x3.png` / `主题_3x4.png` 命名写入默认导出目录（未设置则弹窗选择），重名时自动追加 `_2`、`_3`。

> 默认是两步流程：先只花一次生图额度出 4:3，确认满意后再生成 3:4。需要全自动时在创作台打开「连跑 3:4」。

## 提示词模板

每套预设包含三段文本：

| 字段 | 作用 |
| --- | --- |
| 标题拆分提示词 | 作为 `system` 消息，约束主标题字数、副标题字数和「不得重复关键词」，要求只返回 JSON |
| 4:3 提示词模板 | 定义横版封面的构图、镜头、配色和文字排版，占位符会替换成实际主题与标题 |
| 3:4 提示词模板 | 约束竖版延展时不得压缩、拉伸、裁剪参考图元素，只允许自然延展背景 |

内置默认预设为「暗黑超广角立体字（默认）」：14mm 超广角近大远小透视、巨大 3D 立体字、橙白/蓝白配色、深色真实室内环境与强轮廓光。模板占位符要在生成前替换完，因此模板里不要再嵌套未定义的 `{{...}}`。

## 数据目录

所有数据默认保存在 `~/Library/Application Support/laochen-cover/`（若本机已存在旧版 `CoverStudio/` 目录会自动兼容沿用）：

```
laochen-cover/
├── config.json            # 文本/生图接口配置、默认导出目录、流程开关
├── image_presets.json     # 人物底图预设索引
├── prompt_presets.json    # 提示词预设
├── history.json           # 生成记录索引
├── ReferenceImages/       # 导入的人物底图（PNG/JPEG）
└── History/<记录 UUID>/    # 每次生成的 cover_4x3.png / cover_3x4.png
```

API Key 以明文存于 `config.json`。这是本地单人工具的取舍；在共享 Mac 上使用请注意文件权限，不要把这个目录提交到任何仓库。

## 项目结构

```
.
├── Package.swift                     # SwiftPM 清单（macOS 14+，可执行产物 laochen-cover）
├── build_app.sh                      # release 构建 + .app 打包 + ad-hoc 签名
├── PRODUCT.md                        # 产品定位、目标用户与能力边界
├── DESIGN.md                         # 暗色影院风格设计系统（色板、字体、组件、布局）
├── dist/                             # 打包输出（未纳入版本控制）
└── Sources/CoverStudio/
    ├── CoverStudioApp.swift          # @main 入口、窗口与外观
    ├── Models/AppModels.swift        # 配置、预设、生成记录与内置提示词
    ├── Services/
    │   ├── TextLLMService.swift      # 标题拆分、JSON 容错解析、连接测试
    │   ├── ImageGenService.swift     # 生图请求、URL 补全、连接测试
    │   └── StorageService.swift      # 设置/预设/历史持久化与图片编解码
    ├── ViewModels/StudioViewModel.swift  # 生成流水线、预设 CRUD、导出
    ├── Theme/Theme.swift             # 主题色与按钮/输入框样式
    └── Views/                        # 主窗口、创作台、预设、历史、API 配置
```

整体是 SwiftUI + Observation 的单窗口应用：`StudioViewModel` 持有全部状态并串起「拆标题 → 生图 4:3 → 参考图生图 3:4」，`StorageService` 是唯一的落盘入口，两个 Service 只负责 HTTP。

## 已知限制

- 仅支持 macOS，未启用 App Sandbox，也未做公证与正式签名。
- 生图接口需要兼容 OpenAI 的 `images/generations` 语义，且能接受 `watermark`、`response_format` 字段；对字段校验严格的第三方服务可能直接报错。
- 没有自动化测试；改动解析或 URL 补全逻辑后需要手动回归。
- 生图耗时与费用由第三方接口决定，客户端只设置了 180 秒超时，没有重试与并发控制。
