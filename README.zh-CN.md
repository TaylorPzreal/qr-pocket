# QR Pocket

[English](README.md) | [简体中文](README.zh-CN.md)

一个本地运行的 macOS 菜单栏二维码管理工具。支持生成、保存和复用任意多个二维码，以及与 JavaScript `encodeURIComponent` / `decodeURIComponent` 一致的 URL 编码与解码。

基于 **Rust 启动器 + SwiftUI / AppKit 原生界面**，通过系统 Core Image 生成二维码；没有 WebView，也不需要启动本地服务。

## 功能

- **菜单栏常驻**：点击顶部二维码图标即可搜索、切换、展示已保存的二维码，复制图片或原始内容。关闭管理窗口不会退出应用。
- **二维码库**：每条记录包含名称、原始内容、备注和分组，可新建、编辑、创建副本、删除；支持搜索全部字段，按分组筛选；编辑分组名称即可新建分组，留空为未分组。分组随记录保存，没有记录的分组不单独保留。
- **实时生成**：输入链接或文字后自动预览，支持中文和 emoji；可复制图片、复制内容、导出 PNG。
- **URL 编码 / 解码**：工具固定在二维码工作台右侧，可切换 `encodeURIComponent` / `decodeURIComponent`，实时展示结果；切换二维码时保留工具输入与模式。一键复制或明确将结果应用到当前草稿，保留名称、分组、备注，不自动保存。
- **本地持久化**：不需要账号、网络或服务端，不设保存条目数上限。保存失败保留编辑内容；损坏文件不会被自动覆盖。
- **原生交互**：支持系统深浅色模式，`⌘N` 新建、`⌘S` 保存、`⌘W` 关闭窗口但不退出、`⌘H` 隐藏应用；切换记录、新建或退出前检查未保存修改，删除前确认。

## 开发运行

需要 macOS 13+、Rust 1.83+，以及包含 Swift 5.9+ 的 Xcode / Command Line Tools。项目没有第三方依赖。

```bash
# 安装 Apple 命令行工具（如尚未安装）
xcode-select --install

# 编译并打开原生应用；首次编译需要一些时间
cargo run
```

启动时只在菜单栏添加二维码图标，不再弹出空白 Settings 或管理窗口，不在 Dock 中常驻。关闭窗口后，可以从菜单栏弹窗点击“打开二维码库”再次打开；右下角设置菜单可以退出应用。

尚未保存的二维码草稿和 URL 编码 / 解码输入只保留在当前进程中，不会在重启后恢复。二维码必须点击“保存”后才能在菜单栏复用；URL 编码 / 解码输入不属于二维码草稿的保存提醒范围。

只编译而不打开界面时使用 `cargo build`。启动器也支持以下参数：

```bash
cargo run -- --help
cargo run -- --native-path  # 输出本次构建的原生可执行文件路径
```

## 安装与打包

可以从 [GitHub Releases](https://github.com/TaylorPzreal/qr-pocket/releases) 下载对应架构的 ZIP：Apple Silicon 选择 `arm64`，Intel 选择 `x86_64`。解压后将 `QR Pocket.app` 放到 `/Applications`，打开后点击菜单栏二维码图标。当前界面语言为中文。

从源码构建应用或发布包：

```bash
bash scripts/bundle-macos.sh
open "dist/QR Pocket.app"
bash scripts/release-macos.sh         # 构建 .app、ZIP 与 SHA-256 校验文件
bash scripts/release-macos.sh v0.1.0  # 可选：先检查标签与 Cargo.toml 版本一致
```

以 `0.1.0` 版本、Apple Silicon 为例，产物为：

```text
dist/QR Pocket.app
dist/QR-Pocket-0.1.0-macos-arm64.zip
dist/QR-Pocket-0.1.0-macos-arm64.zip.sha256
```

在下载文件所在目录运行 `shasum -a 256 -c QR-Pocket-0.1.0-macos-arm64.zip.sha256` 可校验压缩包完整性。应用版本和压缩包文件名通过 `scripts/version.sh` 统一读取 `Cargo.toml`，发布打包仅接受 `X.Y.Z` 数字版本号。脚本签名并验证应用后，使用 `ditto` 压缩并生成校验文件。

将 `dist/QR Pocket.app` 拖到“应用程序”即可使用；生成的应用包含独立的原生可执行文件，不依赖项目目录、Rust 或 Swift 开发工具。默认构建当前 Mac 的架构，不包含通用二进制。打包脚本使用 `native/Sources/assets/logo.webp` 生成完整尺寸的 AppIcon.icns；菜单栏继续使用适配深浅色的系统二维码图标。

打包使用本机 ad-hoc 签名，**未进行 Developer ID 签名或 Apple 公证**，不等同于经过公证的正式安装包。macOS 可能阻止打开下载的应用；只打开你信任的软件，操作可参考 [Apple 官方说明](https://support.apple.com/zh-cn/102445)。自动构建不等于完成开发者签名和公证。

不要单独分发 `target/release/qrcode-manager`：它是引用构建目录内原生程序的开发启动器。请分发打包后的 `.app`。修改源码后需要重新打包；已运行的进程不会自动更新到新版本。

## GitHub 自动构建与发布

仓库已提供 [Build and Release 工作流](.github/workflows/build-release.yml)，当前 ad-hoc 签名方案不需要自定义 Secret。

| 触发方式 | 行为 |
| --- | --- |
| 推送到 `main`，或向 `main` 提交 Pull Request | 检查、测试、双架构构建，上传 Actions 构建产物 |
| Actions → Build and Release → Run workflow，选择分支 | 执行相同检查与构建，不创建 GitHub Release |
| 推送 `vX.Y.Z` 标签 | 检查、测试、双架构构建，成功后自动创建 GitHub Release 并上传 ZIP 和校验文件 |

Apple Silicon 使用 `macos-15` runner，Intel 使用 `macos-15-intel`，分别在对应架构本机构建，不进行交叉编译。两边都成功后才发布。Actions 产物保留 14 天，Release 附件持续保留，直到手动删除。构建任务只读仓库，仅发布任务通过内置 `GITHUB_TOKEN` 请求 `contents: write` 权限。私有仓库可能消耗付费 Actions 分钟数；runner 标签生命周期以 [GitHub 官方说明](https://github.com/actions/runner-images) 为准，到期需更新。

GitHub 计划于 2027 年停止提供托管 Intel macOS runner（[官方公告](https://github.com/actions/runner-images/issues/13045)），届时需要自托管 Intel Mac，或调整构建矩阵。

### 首次配置 GitHub

1. 将工作流和脚本提交并推送到 GitHub 的 `main` 分支。
2. 在 **Settings → Actions → General** 开启 Actions，允许工作流使用的官方 `actions/*` action；组织策略需允许发布任务申请 `contents: write`。不需要配置个人访问令牌。
3. 可先在 **Actions → Build and Release → Run workflow** 选择 `main` 手动运行。完成后，在该次运行的 Artifacts 下载对应架构的产物，内含 ZIP 和校验文件。

### 发布版本

1. 修改 `Cargo.toml` 中 `[package].version`，使用新的 `X.Y.Z` 版本号；运行 `cargo check` 同步 `Cargo.lock`，提交版本变更和准备发布的代码。
2. 推送提交，再创建并推送与版本一致的标签。以当前版本为例：

```bash
git push origin main
git tag -a v0.1.0 -m 'QR Pocket 0.1.0'
git push origin v0.1.0
```

3. 在 **Actions → Build and Release** 查看进度。两个架构构建通过后，发布任务自动创建 Release、生成发布说明，并上传四个附件：两个 ZIP 和对应校验文件。

标签与 `Cargo.toml` 版本不符时，会在编译前失败。重新运行标签对应的工作流会更新现有 Release 的同名附件；不要移动已发布标签，有修改应发布新版本。在标签上手动运行工作流也会进入发布流程。此配置**不包含 Developer ID 签名与 Apple 公证**；后续接入需要另外配置证书与凭据。

## 使用示例

1. 点击“新建二维码”，填写名称（例如“测试环境”）、链接和备注，点击保存。
2. 点击菜单栏二维码图标，选择已保存的条目即可展示，方便用手机扫码。
3. 在二维码工作台右侧的“URL 编码 / 解码”工具中选择“编码”，输入 `https://example.com/?q=你好`，得到：

```text
https%3A%2F%2Fexample.com%2F%3Fq%3D%E4%BD%A0%E5%A5%BD
```

编码采用 UTF-8，保留 `A-Z a-z 0-9 - _ . ! ~ * ' ( )`，空格编码为 `%20`（不是 `+`）。完整 URL 中的 `:`、`/`、`?`、`&` 等也会编码，因此结果通常用作另一个 URL 的参数值，而非直接访问。对已编码字符串再次编码会将 `%` 转为 `%25`。切换“解码”可将 `%XX` 按 UTF-8 还原，`+` 保持不变；不完整的 `%`、非法十六进制及无效 UTF-8 会显示错误，不能应用到草稿。工具输入与模式在切换二维码、新建、关闭或隐藏窗口后仍保留于当前进程，不写入磁盘。

## CLI

命令名为 `qrcli`，独立原生可执行文件随 `.app` 打包，不依赖项目目录、Rust 或构建缓存。将新版 `.app` 放入“应用程序”后，执行一次全局安装：

```bash
sudo bash "/Applications/QR Pocket.app/Contents/Resources/install-cli.sh"
qrcli --help
```

安装脚本只在 `/usr/local/bin/qrcli` 创建指向应用内 CLI 的符号链接，不修改二维码库或 shell 配置，不覆盖已有的其他命令。相同路径重复安装无副作用；以后替换同路径的 `.app`，命令也随应用一起更新。仅拖入应用程序不会自动修改全局命令目录。

不使用 sudo 时，可以安装到自己的 bin 目录，并确保它位于 PATH：

```bash
bash "/Applications/QR Pocket.app/Contents/Resources/install-cli.sh" "/Applications/QR Pocket.app" "$HOME/.local/bin"
# 将这一行加入 ~/.zshrc（若尚未配置）
export PATH="$HOME/.local/bin:$PATH"
```

使用示例：

```bash
qrcli --help
qrcli add --name '测试环境' --content 'https://example.com/?q=你好' --group '工作' --notes '联调'
qrcli list
qrcli list --group '工作' --query '测试'
qrcli groups
# 用 add/list 输出中的完整 UUID 替换下方 UUID
qrcli edit UUID --name '新名称' --group '个人'
qrcli edit UUID --group ''           # 移到未分组
qrcli get UUID                      # 原始链接/文字，保持原样且不追加换行
qrcli get UUID --json               # 完整记录 JSON
qrcli get UUID --terminal           # ANSI 黑白二维码，包含静区
qrcli get UUID --png ~/Desktop/qr.png
qrcli delete UUID                   # 直接删除，无交互确认
```

`qrcli` 不带参数只显示帮助，不打开 GUI。`add` / `edit` / `list` / `groups` 输出 JSON；出错写入 stderr 并返回非零退出码。编辑只修改明确提供的字段，未提供的内容保持不变。ID 使用完整 UUID，避免重复名称造成误操作。参数包含空格、中文或 shell 符号时请加引号。

`get` 返回保存的原始链接或文字；这是本地工具，不生成或托管可联网访问的二维码图片 URL。图片可通过 `--png` 导出，或用 `--terminal` 直接展示。终端需要支持 ANSI 背景色，并留出足够宽度（长内容的二维码会更宽）。

开发时仍可使用 `cargo run -- <命令>`，也可使用 `swift run --package-path native qrcli <命令>`。开发或验证时可隔离数据，避免操作真实二维码库：

```bash
qrcli --library /tmp/qr-pocket-demo/library.json add --name demo --content 'https://example.com'
qrcli --library /tmp/qr-pocket-demo/library.json list
# 环境变量对 GUI / CLI 均生效；CLI 的 --library 优先于环境变量
QR_POCKET_LIBRARY=/tmp/qr-pocket-demo/library.json cargo run
```

分组筛选仅显示“全部”“未分组”和各个已命名分组，不附加条目数量。

GUI 在没有未保存草稿时，打开菜单栏弹窗或管理窗口会自动读取外部变化，不提供手动“重新加载二维码库”按钮。自动读取不会清空已保存记录，也不会写入数据文件。已有草稿时不自动替换；如果保存时提示外部修改冲突，请先复制未保存的内容，退出时放弃该草稿，再重新打开应用读取最新记录。

## 数据

默认数据文件：

```text
~/Library/Application Support/QR Pocket/library.json
```

记录以版本化 JSON 原子写入，包含 UUID、名称、内容、备注、分组和创建/更新时间。退出应用后可以备份或迁移该文件。内容保持原样，名称会去掉首尾空白。单个二维码内容最多 **2,000 UTF-8 字节**，界面展示实时计数；这是单码容量限制，不是保存条目数限制。

名称和内容不能全为空白，备注可为空。不同记录可以使用相同内容；保存后该记录移到列表顶部。URL 编码或解码结果超过单码容量时仍可复制，但不能直接创建二维码。

数据是本地明文文件，不适合保存密钥等敏感信息。GUI 与 CLI 使用同一份库，通过文件锁串行提交，并检测读取后发生的外部修改；检测到冲突时拒绝写入并保留草稿。仍请勿用其他编辑器并发改写 JSON，也不要用旧版本应用同时写入。

### 升级兼容与数据保留

数据目录独立于 `.app`、项目目录和 CLI 安装位置。替换 `.app`、重新构建、重装 `qrcli` 或退出后重启，都不会清空二维码列表；GUI 与 CLI 默认读写同一份 `library.json`，不用导入导出。显式设置 `--library` 或 `QR_POCKET_LIBRARY` 时会使用另一份库，看不到默认库不代表原记录已删除。

新版兼容原始 v1 记录（没有 `group` 字段），读取时归入“未分组”；只读命令不改写数据文件。编辑会保留记录 ID、创建时间和未修改字段，其他记录保持不变。格式继续使用 v1，新增分组作为可选字段；旧版能读取基本记录，但旧版写回可能丢失分组，因此不建议降级后继续编辑或与旧版同时写入。未来未知版本会被拒绝读取/写入，不会当作空库初始化。

这不等于自动备份：误删除、磁盘损坏或手动清理数据目录仍可能丢失数据。重要记录请定期备份完整文件。

### 备份与读取失败

1. 退出 QR Pocket，将 `library.json` 复制到安全位置。应用目前不会自动创建备份。
2. 迁移时，在目标 Mac 退出应用后，将完整备份放回相同路径，再重新打开应用。
3. 如果数据损坏或版本不兼容，应用会显示错误并禁用编辑，不会用空库覆盖原文件。可在错误页查看数据位置；先备份，再检查或恢复文件，随后点击“重试读取”（仅错误页显示）。

当前数据格式仍为 `{ "version": 1, "records": [...] }`；新增 `group` 字段，缺少该字段的旧记录自动视为未分组。时间字段采用 Foundation 默认的 `Date` 编码，不是 ISO 8601 文本；建议迁移完整文件，不手工拼接记录。

## 验证

```bash
bash scripts/test-native.sh
cargo fmt --check
cargo clippy --locked --all-targets -- -D warnings
cargo test --locked
bash scripts/test-cli-install.sh
bash scripts/test-version.sh
bash -n scripts/*.sh
bash scripts/release-macos.sh
codesign --verify --deep --strict 'dist/QR Pocket.app'
git diff --check
```

原生测试分为两组：

- `CoreTests`：URL 编码 / 解码（含无效编码与 UTF-8 拒绝）、输入验证、草稿修改追踪、增删改查、搜索、重启后恢复、超过一千条记录、损坏/不兼容文件保护、写入失败不修改内存，以及 PNG 实际解码（包含中文和 emoji）、白色静区与最大长度生成、旧记录分组兼容、CLI 增删改查与过期写入拒绝。
- `AppTests`：保存与重启恢复、失败时保留草稿、损坏文件禁用编辑、实时预览、创建二维码时保留编码输入，保存最新修改后创建副本、分组筛选、编码 / 解码结果显式应用、错误时保留草稿、切换记录保留工具状态与外部修改草稿保护。

定向运行示例：`bash scripts/test-native.sh --filter AppModelTests`。测试使用隔离的临时数据路径，不操作实际二维码库。

`cargo test` 仅验证 Rust 启动器的测试目标；核心功能及界面状态测试请使用 `bash scripts/test-native.sh`。目前没有保存的 GUI 自动化回归测试。

修改 UI 后建议额外人工检查：新建并保存、切换与搜索记录、未保存修改的保存/取消/放弃、创建副本、菜单栏展示与复制、PNG 导出、⌘W 关闭后重开、⌘H 隐藏后重开、右侧 URL 工具切换记录保留输入、深浅色模式。请勿用真实数据做删除测试。

## 项目结构

```text
.
├── .github/workflows/build-release.yml # 双架构构建与标签发布
├── AGENTS.md                  # 编码代理的架构、行为约束和验证指南
├── Cargo.toml / Cargo.lock    # Rust 包与工具链要求
├── build.rs                   # Cargo 构建时编译 Swift 原生应用
├── src/main.rs                # 原生应用开发启动器
├── native/
│   ├── Package.swift          # Swift 包及测试 target
│   ├── Sources/Core/          # 记录、草稿、持久化、URI 编码、二维码渲染
│   ├── Sources/CLI/           # 独立 qrcli 入口
│   ├── Sources/App/           # SwiftUI 界面、AppModel、AppKit 菜单栏与窗口
│   └── Tests/                 # CoreTests 与 AppTests
├── scripts/
│   ├── test-native.sh         # 原生测试入口
│   ├── bundle-macos.sh        # 构建并签名独立 .app
│   ├── release-macos.sh       # 构建 ZIP 与 SHA-256 校验文件
│   ├── version.sh             # 读取版本并校验发布标签
│   ├── test-version.sh        # 发布版本校验测试
│   ├── install-cli.sh         # 安装全局 qrcli 命令
│   └── test-cli-install.sh    # 隔离验证 CLI 安装与冲突保护
└── docs/superpowers/          # 设计与实施记录
```

`build.rs` 将 Swift 原生程序路径注入 Rust 启动器，启动器通过 `exec` 交给原生应用运行。`AppModel` 维护共享 UI 状态；`LibraryStore` 在磁盘写入成功后才更新内存；`QRRenderer` 提供带白色静区的二维码图像与 PNG 数据。

## 常见问题与限制

- **Swift 编译器不可用**：检查 `swift --version` 与 `xcode-select -p`，确认选中的 Xcode / Command Line Tools 包含 Swift 5.9+。
- **非 macOS 或交叉编译失败**：目前仅支持在目标 Mac 上为当前架构本机构建，不提供 Linux、Windows 或 universal binary 构建。
- **受限环境中测试或 release 构建报权限错误**：Core Image、临时文件访问、SwiftPM 缓存或 `dsymutil` 可能被执行沙箱限制。请在具备授权的本地环境运行，不要为了通过测试关闭数据保护逻辑。脚本中的 `--disable-sandbox` 仅作用于 SwiftPM，不解除外层执行环境的限制。
- **扫描复杂二维码困难**：较长内容会增加二维码密度，可尝试导出 PNG 后放大展示或缩短内容。预览与导出始终保持黑码白底。
- **功能边界**：暂不支持二维码图片识别、云同步、批量导入导出、开机自启动配置和自动备份。PNG 导出不等于二维码库备份。
