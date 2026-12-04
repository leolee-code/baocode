# 外联与安全策略（本仓库的硬性约束）

本仓库是 BaoCode 的公司内部分支。和上游相比，它**删掉了所有连到 BaoCode 发布方服务的代码**，以及**会让代码或对话内容离开本机的可选功能**。以后从上游合并代码、或自己加功能时，必须遵守下面的规则。

规则由 `test/policy/egress_policy_test.dart` 自动检查（PR 的 CI 会跑，本地用 `flutter test test/policy`）。**检查失败时，不要顺手放宽白名单让它通过**：先读本文件，确认改动符合规则，在本文件写明原因，经人工评审后才能把新条目加进测试的白名单。

## 规则

### 1. 不连 BaoCode 发布方的任何服务

代码里不得出现 `baocode.dev` 及其子域名。下列功能已删除，不得重新引入：

| 已删除 | 原来连到哪里 | 原路径 |
| --- | --- | --- |
| 使用统计（遥测） | `stats.baocode.dev/v1/ping` | `lib/telemetry/` |
| 自动更新、检查更新 | `dl.baocode.dev/releases/latest.json` | `lib/update/`（只保留 `version.dart`） |
| 诊断日志上传 | `stats.baocode.dev/v1/diagnostics` | `lib/diagnostics/diagnostics_upload.dart`、`diagnostics_bundle.dart` |
| 渠道版（归因、渠道账号登录） | `baocode.dev/activate`、`stats.baocode.dev/v1/attribution`、渠道商站点 | `lib/channel/`、`BAOCODE_CHANNEL` 编译开关 |
| 推荐上游列表 | `baocode.dev/featured/upstreams.json` | `lib/models/featured_upstreams*.dart` |
| 上游一键导入 | `baocode.dev/import` → `baocode://provider/import` | `lib/models/upstream_import.dart` |
| Windows 的 BaoCode Bash 下载（现在从源码构建、随安装包携带，见下文“随包携带的 BaoCode Bash”） | `dl.baocode.dev/tools/bash-exe/` | `lib/bash_exe/` |
| 浏览器扩展的商店/下载入口 | `dl.baocode.dev`、`baocode.dev/dl/browser-extension` | `lib/browser/extension_store.dart`（现在扩展随应用资源打包，见下） |
| GitHub Star 弹窗与关于页上游反馈链接 | `github.com/baocode-dev/baocode`（及其 `/issues`） | `lib/tips/star_prompt.dart`、`lib/settings/pages/about_page.dart` 中的上游链接 |
| SSH 远程服务端的按需下载 | `dl.baocode.dev/releases/remote/` | `DownloadedServerBinaries`（现在随安装包携带，见下） |
| 发布流水线 | 发布方的 R2 存储 | `.github/workflows/` 里除 `checks.yml` 外的全部 |

要升级版本：拉代码、自己构建、自己分发。SSH 远程用的服务端由 `tool/build_remote_server.dart` 在本地构建，打包脚本把它放进安装包，应用**只用随包携带的构建，不下载**。

注意：一台机器只能构建部分平台的服务端。Linux 各架构在哪都能构建；macOS 的只能在 Mac 上构建（另一种架构要用 `--macos-<arch>-dart` 指定对应的 Dart）；Windows 的只能在 Windows 上构建。所以在 Mac 上打的包能连 Linux 主机和同架构的 Mac 主机，连不了 Windows 主机。要全平台支持，需要在各平台分别构建后汇到同一个 `build/remote/` 再打包。

浏览器扩展：仓库里的 `browser_extension/` 作为应用资源打进安装包（`pubspec.yaml` 的 assets）。用户在"设置 → 浏览器"或浏览器欢迎页点"显示文件夹"，应用把它写到数据目录的 `browser-extension/`，再由用户在 Chrome 里以"加载已解压的扩展程序"方式加载（`lib/browser/extension_folder.dart`）。**不要恢复 Chrome 应用商店的入口**：商店版本由发布方上传并自动更新，不经过我们审查，而扩展有 `debugger` 权限。扩展的 `manifest.json` 不得加 `update_url`，`background.js` 不得发起网络请求，测试会检查。

### 2. 内容不经第三方中转

下列功能会让会话内容、项目文件或指令经过本机和模型上游之外的地方，已删除，不得重新引入：

- **手机连接**（`lib/link/`、`packages/bao_link`、`packages/bao_iroh`）：中继 `relay-*.baocode.dev`、局域网广播、手机远程读文件和下指令。
- **iPhone 推送**（`lib/link/phone_push.dart`）：会话标题和消息正文经 `push.baocode.dev` 转发。
- **机器人 Bots**（`lib/bots/`）：以 `bypassPermissions` 无人值守运行。
- **渠道版**：强制把第三方中转商作为唯一上游。

- **Gitee 和 GitCode 账号**（`lib/forge/` 里的 `GiteeApi`、`GitCodeApi`）：公司不用。代码托管账号只支持 GitHub 和 GitLab（含自建实例）。

模型上游（设置 → 模型）保留，由使用者手动配置。**只能配置公司批准的上游**；应用内不得出现任何推荐、预置或一键添加第三方上游的入口。

### 3. 提交不署名

`chat.commitAttribution` 的默认值是 `none`：agent 写的提交和 PR 默认不加任何署名行。`BaoCode <noreply@baocode.dev>` 这个选项已删除；想要 Claude Code 自己的署名可手动选 `agent`。

### 4. 新增联网必须过评审

- 每个发起连接、监听端口或加载远程图片的 Dart 文件（`HttpClient`、`Socket.connect`、`ServerSocket.bind`、`Image.network` 等）都登记在测试的白名单里，并注明它跟谁通信。扫描范围是 `lib/` 和各子包的 `lib/`、`bin/`、`hook/`。
- 代码字符串里出现的每个域名都登记在测试的白名单里，不管它是怎么写的（`https://…`、`Uri.https('…')`、`wss://…`）。
- 原生层（`macos/`、`windows/runner/`、`linux/runner/`）里用到联网 API 的文件都登记在测试的白名单里。
- `pubspec.lock` 里解析出的每个包（含各子包的依赖和间接依赖）都登记在测试的白名单里。新增依赖前要看它是否联网、是否带统计或崩溃上报。应用代码不得使用 `package:http`。
- 监听端口只能绑定 `127.0.0.1`。
- 不得加入任何统计、埋点、崩溃上报 SDK，也不得把日志、崩溃报告或使用数据发到任何地方。
- 自动下载的东西只有两个：Claude Code CLI（来自 `downloads.claude.ai`，校验大小和哈希），只在用户选择使用 CLI 而本机没有时发生；Antigravity CLI（`agy`，来自 `storage.googleapis.com/antigravity-public/antigravity-cli/`，按发布清单校验 SHA-512），只在用户点安装、更新或在卡片里确认安装时下载，但打开 Antigravity 上游的设置页会自动向发布清单查一次最新版本（见下文“移植上游的 Antigravity（ACP 内核）”）。

#### 目前允许的全部外联

| 对象 | 什么时候 | 发什么 |
| --- | --- | --- |
| 用户配置的模型上游 | 每次对话、生成图片、列出模型 | 对话内容和代码 |
| `api.anthropic.com` | 用 Claude Code 自己的登录查询用量 | 本机 Claude Code 的登录令牌 |
| `auth.openai.com`、`chatgpt.com`、`api.openai.com` | 用户添加了 ChatGPT（Codex）账号 | 该账号的令牌和对话内容 |
| `downloads.claude.ai` | 本机没有 Claude Code CLI 且用户选用它 | 无用户数据 |
| `antigravity-cli-auto-updater-974169037036.us-central1.run.app` | 打开 Antigravity 上游的设置页时查一次最新版本；用户点安装、更新时 | 无用户数据（只有平台名） |
| `storage.googleapis.com`（只限 `antigravity-public/antigravity-cli/`） | 用户点安装或更新 agy，或在 SSH 项目的卡片里确认安装 | 无用户数据 |
| agy CLI 连的 Google 服务 | 用户添加了 Antigravity ACP 上游，会话用它的模型 | 对话内容和代码；登录走浏览器的 Google OAuth。作为模型上游，要公司批准才能用 |
| GitHub、GitLab（含自建） | 用户在"设置 → 账号"里添加了账号 | 令牌、相关 Issue 和 PR 的内容 |
| 用户添加的 MCP 服务器、hooks 里的地址 | 按用户配置 | 按用户配置 |
| 已启用插件声明的本机地址（只限 `localhost`、`127.0.0.1`、`::1`） | 用户点输入框上方的插件按钮 | 插件写好的请求 |
| 用户的 SSH 主机 | 打开远程项目 | 经系统的 `ssh`。在 SSH 主机上用 Antigravity 时，本机回环地址上的代理会反向转发过去，远程 agy 的流量经本机代理出去 |
| `open-vsx.org` | 用户浏览或安装主题扩展 | 搜索词 |
| 语言服务器的下载源（GitHub Releases、npm、PyPI、Go、crates.io 等） | 用户在界面里点安装某个语言服务器 | 无用户数据；**不校验哈希**，部分通过本机的 npm、pip、go、cargo 安装 |
| 模型上游站点的图标 | 添加上游后取一次站点图标 | 无用户数据 |
| Stash 里链接的标题、Markdown 和 Stash 里的远程图片 | 内容里有链接或远程图片时 | 无用户数据，但对方能看到本机 IP |
| agent 的网页抓取和搜索工具 | agent 调用时 | agent 给出的网址和查询 |
| `www.google.com`、`www.baidu.com`、`www.youtube.com`、模型接口地址 | 用户在"设置 → 网络"里点连通性测试 | 无用户数据 |
| `cdn.jsdelivr.net` | 首次启动取一次 emoji 图集 | 无用户数据 |

构建时（不是应用运行时）打包脚本还会下载：Windows 的 OpenSSH（GitHub Releases）、Inno Setup、WebView2 的 nuget 包；构建 BaoCode Bash 时，rustup 安装固定版本的 Rust 工具链（`static.rust-lang.org`），cargo 按 `Cargo.lock` 从 crates.io 拉 crate。

#### 测试查不到的情况

`test/policy` 是静态文本检查，下面这些它发现不了，合并上游代码时要靠人看：

- 通过子进程联网（代码里调用 `git`、`npm`、`curl`、`ssh` 等命令）。
- 域名被拆成三段以上、用变量拼接，或从配置、环境变量、服务端返回的数据里读出来。
- 依赖包内部的联网行为：白名单只管"多了哪个包"，不管包升级后做了什么。
- 原生代码里没有列在检查关键字中的联网方式。
- `tool/` 下的构建脚本、`site/`、`web/` 不在扫描范围内。

## 从上游合并代码时

1. 合并后先跑 `flutter analyze` 和 `flutter test test/policy`。
2. 冲突里凡是涉及上表路径的，**一律保留删除**。上游在别处新增了对这些模块的调用，就把调用点删掉，不要把模块加回来。
3. 上游新增的功能，逐个看它是否联网、连到哪里、发什么。连 `baocode.dev` 的删掉；让内容经第三方中转的删掉；其余的按规则 4 登记。
4. 测试的白名单有任何改动，都要在 PR 描述里单独列出并说明原因。

## 合并上游 2.0.1 时加进白名单的条目

合并上游 2.0.1（分支 `merge/upstream-2.0.1`）后，`test/policy` 报出下面两条。两条都**没有新增外联对象**，经人工评审后已加进 `test/policy/egress_policy_test.dart` 的白名单：

| 条目 | 来自 | 实际做什么 | 连到哪里 |
| --- | --- | --- | --- |
| 联网文件 `packages/bao_agent/lib/src/engine/isolate.dart` | 上游 #1048（信任本机证书） | 内置核心的 isolate 里用 `HttpOverrides` 让它建的 `HttpClient` 额外信任本机的根证书（公司 CA、代理的证书）。证书由主进程读本机证书库后传进来（macOS 调 `/usr/bin/security`，Windows 调 `powershell.exe`，Linux 读系统证书文件），不经网络。 | 不变：仍是用户配置的模型上游 |
| 域名 `arc.app` | 上游 #1072（区分不同浏览器） | `lib/browser/browser_bridge.dart` 里按可执行文件路径认浏览器名字的规则，匹配 `/Applications/Arc.app/...`，不是网址。 | 无 |

同一次合并里，Claude Code CLI 新增了环境变量 `NODE_EXTRA_CA_CERTS`（指向数据目录里导出的本机证书 PEM），作用同上，也不连新地址。

## 截图和图片转 JPEG 带来的新依赖

从上游 #1196 移植了其中两部分（分支 `merge/upstream-jpeg-images`）：浏览器工具的截图在缩放或标注后仍存成 JPEG（质量 75）；输入框附的不透明 PNG 在转成 JPEG（质量 85）更小时转。图片由 Flutter 解码，`package:image` 只负责把像素编码成 JPEG（`lib/images/jpeg_images.dart`），编码后再解码一次核对尺寸，不对就保留原图。上游同一提交里给 Antigravity 请求做 gzip 和手机连接的部分没有移植。

这给 `pubspec.lock` 带来三个新包，`test/policy` 因此报错。三个包都**不联网、不新增外联对象**，经人工评审后已加进 `test/policy/egress_policy_test.dart` 的包白名单：

| 包 | 怎么来的 | 实际做什么 | 联网情况 |
| --- | --- | --- | --- |
| `image` 4.13.1 | 应用直接依赖；合并上游 #1271 后内置核心 `bao_agent` 也直接依赖 | 纯 Dart 的图片编解码库。应用里只用 `encodeJpg`；内置核心用它解码、缩放 agent 读到的图片，再编码成 PNG 或 JPEG（见下文“合并上游到 #1405”一节） | `lib/` 里没有 `HttpClient`、`Socket` 等联网 API，没有 `hook/`（构建时不下载东西）。出现的网址都在注释里 |
| `archive` 4.7.1 | `image` 的依赖 | 纯 Dart 的 zip/gzip/tar 等压缩库，`image` 用它处理 PNG 的 deflate | `lib/` 里的 `HttpClient` 只出现在文档注释的示例里，没有 `hook/` |
| `posix` 6.5.4 | `archive` 的依赖 | 用 FFI 调本机 libc（macOS 是 `/usr/lib/libSystem.dylib`），`archive` 解压文件时设置文件权限才用。JPEG 编码路径用不到它，库是按需加载的 | 不联网，没有 `hook/`；`Socket` 只出现在判断文件类型的 `isSocket` 里 |

`posix` 依赖的 `ffi`、`meta`、`path` 原来就在白名单里。

## 合并上游到 #1405 时加进白名单的条目

分支 `merge/upstream-2026-11-29` 从上游（截至 #1405，2026-11-29）移植了 52 个不碰已删模块的提交，外加 #1390 和 #1265 里内核上下文窗口的三行改动（#1265 的其余部分是 Antigravity 和侧栏，未移植）。没有新增外联对象、白名单外的依赖、代码里的域名或原生联网代码。`test/policy` 只报出下面一条，它**直接连接的只有本机的回环地址**，经人工评审后已加进 `test/policy/egress_policy_test.dart` 的白名单：

| 条目 | 来自 | 实际做什么 | 连到哪里 |
| --- | --- | --- | --- |
| 联网文件 `lib/customize/plugin_slot_http_io.dart` | 上游 #1367（输入框上方的插件按钮） | 已启用的 Claude Code 插件可以在 `plugin.json` 的 `ui.slots` 里声明输入框上方的按钮或开关，动作是写插件自己的配置文件，或者发一个 HTTP 请求。HTTP 请求只在用户点按钮时发出；地址只能是 `localhost`、`127.0.0.1`、`::1`（`lib/customize/plugin_ui_slots.dart` 的 `isLoopbackHttpUri`，解析时和发送前各查一次）；不走代理（`findProxy` 是 `DIRECT`），不跟随重定向，连接、发送、等响应、读完响应各 5 秒超时，请求头不能改 `Host`，请求体是 `plugin.json` 里写死的字符串，不带用户数据。写文件只能写在 Claude 配置目录内，`settings.json`、`hooks`、`plugins`、凭据等核心文件不能写，并且会解析符号链接，防止通过链接写到别处。 | 本机上由插件指定的端口。直接连接只限回环地址；但本机监听的服务可能再转出去：本机的代理或开发服务器，以及本应用的 SSH 端口转发（`lib/remote/port_forwards.dart` 会把远程终端里出现的端口自动转发到本机同号端口，这时 `localhost` 上的请求会到用户的 SSH 主机） |

它也已列进上面“目前允许的全部外联”表。

同一批里还有几项测试查不到、靠人看过的改动，都不新增外联对象：

- 上游 #1315：推送因远端有新提交被拒时，提示用户先拉再推。`git pull` 只在用户确认后执行，连的仍是仓库原来的远端。
- SSH 跳板机和 OTP 的几个修复仍然通过系统的 `ssh` 连用户配置的主机。其中到跳板机的连接现在复用（`packages/bao_remote/lib/src/client/ssh_servers.dart` 写入 `ControlMaster auto`、`ControlPersist 30m`），在后台最多保留 30 分钟；退出应用时关掉（`lib/remote/ssh_host.dart`），应用崩溃时会留下来直到超时。
- 上游 #1292：会话里有 agent 用 CronCreate 或 ScheduleWakeup 排好的任务时，会话不显示也不释放 Claude Code 进程，任务到点后会继续调用模型上游，无人值守。连的仍是用户配置的上游。
- 上游 #1271：内置核心（`packages/bao_agent`）直接依赖 `image`，`packages/bao_agent/lib/src/tools/image_fit.dart` 用它把 agent 读到的图片解码、缩放，再编码成 PNG 或 JPEG。`pubspec.lock` 没变，`image` 原来就在白名单里，不联网。

## 合并上游到 #1405 的第二批

分支 `merge/upstream-2026-11-29-rest` 又移植了 24 个上游提交，大多要手工去掉已删模块（手机连接、机器人、渠道版、自动更新、服务端下载、推荐上游）和未合入的 Antigravity 的部分，每个提交的说明里写了去掉了什么。`test/policy` 没有报出新条目：没有新增联网文件、代码里的域名、依赖或原生联网代码，白名单没有改动。

没合的：上游 #1310（git 自动 fetch，后台定时联网）和 #1191（网页步骤取站点图标）等待决定，与它们相连的部分都去掉了；#1377 只带了提交信息规则，没带自动 fetch 的设置行。

测试查不到、靠人看过的几项，都不新增外联对象：

- 上游 0eae60e4：打开 SSH 远程项目时，把本机 `~/.claude/skills` 里的用户 skills 复制到远程主机的临时目录（`lib/remote/remote_skills.dart`，单个文件 1 MB、单个 skill 2 MB、合计 8 MB 封顶），远程的 Claude Code 和内置核心用 `--add-dir` 加载，不改远程的 `~/.claude/skills`。**默认开**，设置项 `remote.shareUserSkills`，在"设置 → SSH"里可关。内容只到用户自己的 SSH 主机，经系统的 `ssh`。
- 上游 #1344：远程服务端启动时删除远程主机上旧版本的 `~/.baocode-server/<VERSION>/`，最多保留 3 个。只删远程主机上的本地文件。
- 上游 52b267ae：SSH 启动器可以直接上传已压缩的服务端构建（`GzippedRemoteServerBinaries`）。上游用它上传下载来的 `.gz`；本仓库不下载服务端，`DownloadedServerBinaries` 仍然删除，这个接口目前没有实现者，启动器照旧在本机压缩随包的构建再上传。
- 上游 66ae1eba：对话里切换内核的分隔线。上游用于 Claude Code 和 Antigravity 之间切换；本仓库只有 Claude Code 一个内核，这部分保留但不会出现，除非对话记录自己写明了别的 `kernelId`。同一提交的会话索引搜索只读本机或远程主机上的对话记录。
- 上游 #1323：新用户第一次启动时创建 `~/BaoCode` 并显示一段录好的演示对话，不运行任何东西。演示里有几个外部网址，只是文字，不取图片或图标。
- 上游 #1288：发送的图片另存为本机文件（数据目录），告诉 agent 文件路径；远程项目不存。
- 上游 685fdb77：跳板机的密码按提示里的 `user@host` 存进系统钥匙串，不同目标经同一跳板机时复用，不再重复询问。存储方式不变。

## 合并上游到 2026-12-03 的第一批

分支 `merge/upstream-2026-12-03` 从上游 #1405 之后的提交里移植了 22 个在 main 上没有冲突的（最新到 2026-12-03 的 #1495），原样 cherry-pick，没有删改。没有新增依赖、代码里的域名或原生联网代码。`test/policy` 报出下面一条，经人工评审（包括下面说的不要认证的 SOCKS5 代理）后已加进 `test/policy/egress_policy_test.dart` 的白名单：

| 条目 | 来自 | 实际做什么 | 连到哪里 |
| --- | --- | --- | --- |
| 联网文件 `packages/bao_remote/lib/src/client/ssh_launcher.dart` | 上游 #1412（Windows 上 SSH 更稳定） | 本机是 Windows 时（`useDynamicForward` 默认只在 Windows 上开，WSL 除外），连远程主机不再只走 `ssh` 的标准输入输出，而是启动 `ssh -D 127.0.0.1:<随机端口>`，再经这个 SOCKS5 端口连到远程主机回环地址上服务端守护进程的端口（服务端以 `--tcp` 运行，连上后先核对令牌，这部分原来就有）。这个文件新增的联网代码只有两处：在 127.0.0.1 上临时绑一个端口取得空闲端口号后立即关掉（`_reserveLocalPort`），以及连本机 127.0.0.1 上的 SOCKS5 端口（`connectViaSocks5`，目标只能是 IPv4 地址，实际传的是远程的 `127.0.0.1`）。转发被拒时回退到原来的标准输入输出。macOS、Linux 上不变。 | 直接连接只限本机回环地址；数据经系统的 `ssh` 到用户的 SSH 主机，和原来一样 |

评审时请注意：`ssh -D` 开的是**不要认证的 SOCKS5 代理**，会话期间一直监听本机 127.0.0.1 的那个端口。本机任何进程都可以用它经用户的 SSH 主机连到那台主机能连到的任何地址，不只是服务端的端口。只在 Windows 客户端上出现。

同一提交里其余的改动不新增外联：`ServerAliveInterval` 从 15 秒改成 30 秒并加 `TCPKeepAlive=no`；空闲时心跳变稀；后台重连时不再弹出 2FA 提示；自动重连连续失败 10 次后停下，等用户点"重新连接"。

测试查不到、靠人看过的几项，都不新增外联对象：

- 上游 #1522：浏览器工具截图时把原图另存一份并把路径告诉 agent。本机项目存在系统临时目录的 `baocode-screenshots/`，SSH 远程项目存在远程主机的 `/tmp/baocode-screenshots/`（经已有的远程连接写入），7 天后清理。
- 上游 #1511：macOS 的通知用同一个 `threadIdentifier` 分组，只影响本机通知中心的显示。
- 上游 #1455：`~/.ssh/config` 里的主机也能选内核，仍经系统的 `ssh`。

没合的：

- 39 个和 main 有冲突的提交，留给第二批。
- Antigravity（上游 #1209 起的第二个内核，经 ACP 运行 Google 的 agy CLI）本分支一直没有，所以 #1405 之后它的 10 个修复也合不进来，要先移植整个内核（上游有 66 个提交碰过它）。上游的实现会**从 Google 的发布源下载和更新 agy CLI**（`antigravity-cli-auto-updater-….run.app` 的清单、`storage.googleapis.com` 的构建，校验 SHA-512；远程项目在本机下载后上传），在 macOS 上用 `/usr/bin/security` 读钥匙串里 agy 登录项的元数据（不读密码），对话内容发往 Google。这和当时规则 4 的“自动下载的东西只有 Claude Code CLI”冲突，后来单独移植并经评审，见下文“移植上游的 Antigravity（ACP 内核）”。
- 远程屏幕、手机连接、推荐上游、发版和官网的提交，以及等决定的 #1310、#1483。

## 移植上游的 Antigravity（ACP 内核）

分支 `merge/upstream-antigravity`（在 `merge/upstream-2026-12-03` 之上）移植了上游的 Antigravity 内核：应用经 ACP（Agent Client Protocol）驱动 Google 官方的 Antigravity CLI（`agy`），把它当作一种上游协议“Antigravity ACP”（设置 → 模型 → 添加上游 → 协议）。上游有 66 个提交碰过它，很多夹着本仓库已删的模块，所以没有逐个 cherry-pick，而是取上游最新的 Antigravity 文件，再把接入点逐段移植进共享代码（内核、translator、会话、模型设置、远程启动）。下面的条目经人工评审后已加进 `test/policy/egress_policy_test.dart` 的白名单。

没移植的：

- 上游 #1176“Antigravity 账号作为上游”：应用自己冒充 Antigravity 客户端（用它的 OAuth 客户端密钥），直接调用 Google 的内部接口 `cloudcode-pa.googleapis.com`，并改写系统提示里会被 Google 拦截的句子，绕过 Google 的检查。上游自己也已停止让新上游选它（理由是 Google 的条款不允许在其官方工具之外使用）。ACP 内核不依赖它。
- Gemini 协议（#1354）、`@` 提到 swarm 成员（属于 Agent Teams 的提及功能）、网页步骤取站点图标（#1191）、机器人的 ACP 支持。
- 上游给 `packages/bao_remote` 加的开发依赖 `test`：没加，那 4 个测试移到了 `test/remote/acp/`，改用 `flutter_test`，`pubspec.lock` 不变。

### 外联

| 对象 | 什么时候 | 发什么 |
| --- | --- | --- |
| `antigravity-cli-auto-updater-974169037036.us-central1.run.app`（agy 的发布清单） | 打开 Antigravity 上游的设置页时自动查一次最新版本；用户点安装、更新时 | 无用户数据（请求带平台名，如 `darwin_arm64`） |
| `storage.googleapis.com/antigravity-public/antigravity-cli/` | 用户点安装或更新（本机），或在输入框上方的卡片里确认安装（SSH 主机） | 无用户数据。只接受这个前缀下的地址，按清单里的 SHA-512 校验 |
| agy CLI 自己连的 Google 服务 | 会话用 Antigravity 的模型时 | 对话内容和代码（和其他模型上游一样）；登录走浏览器的 Google OAuth。agy 的自动更新由环境变量 `AGY_CLI_DISABLE_AUTO_UPDATE=true` 关掉。agy 是 Google 的二进制，它自己是否有统计无法从这里审计 |

SSH 主机上：远程服务端先在主机上直接下载（短超时探测），连不上 Google 时由本机下载后经 SSH 上传。启动远程的 agy 时，应用把本机的代理设置传过去；代理在本机回环地址上时，经 `RemoteClient.forward` 反向转发到远程主机（`lib/remote/remote_proxy.dart`），也就是**远程主机上 agy 的流量会经本机的代理出去**。

只读本机、不发出的：在 macOS 上用 `/usr/bin/security find-generic-password -s gemini -a antigravity`（不带 `-w`）读钥匙串里 agy 登录项的元数据，不读密码；读 `~/.gemini` 下 agy 的登录文件，在本机解析 `id_token` 得到邮箱，用来显示当前账号。SSH 主机上把那台主机自己 `~/.gemini` 的登录复制进 BaoCode 独立的 agy 目录，不跨机器。

### 加进白名单的条目

| 条目 | 实际做什么 | 连到哪里 |
| --- | --- | --- |
| 联网文件 `packages/bao_remote/lib/src/acp/agy_release.dart` | 取 agy 的发布清单、下载构建并校验 | 上面两个 Google 地址 |
| 联网文件 `packages/bao_remote/lib/src/server/server_agy.dart` | 远程服务端在 SSH 主机上安装 agy（同上），按传来的代理环境变量设置 `findProxy` | 从 SSH 主机连上面两个 Google 地址 |
| 联网文件 `packages/bao_remote/lib/src/acp/mcp_http_server.dart` | 在 `127.0.0.1` 的随机端口开 HTTP 服务，路径带随机令牌，把 BaoCode 的 SDK MCP 工具提供给 agy 调用 | 只限本机回环 |
| 联网文件 `lib/remote/remote_oauth_bridge.dart` | 在 SSH 主机上登录 agy 时，本机绑定 `127.0.0.1:<agy 的 redirect_uri 端口>`，把浏览器的 OAuth 回调经 SSH 连接转给远程主机的回环端口 | 只限本机回环；内容到用户自己的 SSH 主机 |
| 域名 `accounts.google.com` | `remote_oauth_bridge.dart` 用它认出 agy 打印的登录网址，交给用户的浏览器打开；应用不连它 | 无 |
| 域名 `antigravity-cli-auto-updater-974169037036.us-central1.run.app`、`storage.googleapis.com` | 见上表 | 见上表 |

`lib/models/model_icons.dart` 里还写了 `antigravity.google`，只用来认出用随包的 Antigravity 图标（`assets/provider_logos/antigravity.png`），不去取它的站点图标。

评审时一并改了上面的规则：规则 4 的自动下载加上 agy（只在用户点安装或确认时下载，但打开设置页会自动查版本），“目前允许的全部外联”表加上了这几行。Antigravity 作为模型上游，对话内容发给 Google，和其他上游一样要公司批准才能用。

## 合并上游到 2026-12-03 的第二批

分支 `merge/upstream-2026-12-03-rest` 移植了第一批里有冲突的提交中的 29 个，外加 #1405 之前的 8dfb7b21（压缩分隔线；它的 Antigravity 部分在移植 Antigravity 时已经有了）。冲突里涉及已删模块（手机连接、渠道版、BaoCode Bash 的界面、发布文档）和未合入的上游改动（git 自动 fetch #1310、Antigravity 账号上游 #1176、`@` 提到 swarm 成员）的部分都去掉了，每个提交的说明里写了去掉了什么。`test/policy` 没有报出新条目：没有新增联网文件、代码里的域名、依赖或原生联网代码，白名单没有改动。

测试查不到、靠人看过的几项，都不新增外联对象：

- 上游 #1460：远程项目按编码读写文件，多了两个远程调用（`fs/readEncoded`、`fs/writeEncoded`），走已有的 SSH 连接。编码表是纯 Dart（`packages/bao_agent/lib/src/encoding/`），不联网。
- 上游 #1456、#1457、#1448、#1432、#1473：SSH 的模型选择、远程 CLI 的查找、延迟连接、OTP、重连和命令行重新打开 SSH 项目，都经系统的 `ssh` 连用户配置的主机。#1457 在 Windows 上用 `taskkill` 结束本机卡住的 `ssh` 进程。
- 上游 #1275：Windows 上浏览器桥接的端口文件改放到 `%LOCALAPPDATA%\BaoCode\`（经 FFI 调 `SHGetKnownFolderPath`），连接仍只在 127.0.0.1。
- 上游 844f47cc：对话里可以内嵌显示系统临时目录（`/tmp`、`/private/var/folders` 等）里的图片，只读本机或远程主机上的文件。

没合的：

- “计划停靠在输入框上方”那一组 7 个（61fcf77b、f545813d、01e914dd、f8bd1800、7df65fc9、31027224、9629bdfb）：建立在上游另外的界面改动之上，包括网页步骤取站点图标（#1191，会联网取网站图标，等决定），等决定。
- #1445（侧栏关注排序）和它依赖的 #1392（侧栏最近关注弹窗）：上游在它们之前还改过侧栏多次，差得太多。
- #1423、#1478：本仓库已有同样的改动（#1478 在移植 Antigravity 时带过来了）。

## 随包携带的 BaoCode Bash

Windows 安装包带有 BaoCode Bash（`bash\bash.exe`），agent 默认用它跑命令。它从 `third_party/bash-exe/` 的源码构建（上游 commit `b649c538`，git subtree 引入），应用**不下载它**。来源、构建和升级步骤见 `docs/bash-exe.md`。

引入前做过静态审计：没有遥测、自动更新、崩溃上报，也没有后台联网；代码里出现的网址只是帮助文本、测试数据和识别命令输出的规则。注册表只读 `HKLM\SOFTWARE\GitForWindows` 的安装路径。不写默认的命令历史文件（`bash -c` 时连 `HISTFILE` 都不继承）。

**会联网的只有下面几个命令，都要用户或 agent 显式执行**，和 `git`、`curl` 一样：

| 命令 | 连到哪里 | 源码 |
| --- | --- | --- |
| `rsync` 连远程：`rsync://主机/…`、`主机::模块` | 直连对方的 rsync 守护进程（TCP 873）。只做客户端，不支持 `--daemon`，不监听端口 | `crates/pi-builtins/src/rsync/transport.rs`、`transport/tcp.rs`、`transport/tcp/sock_windows.rs`（`sock_unix.rs` 是 Unix 版） |
| `rsync` 连远程：`主机:路径` | 启动 `ssh`（或 `-e`、`RSYNC_RSH` 指定的程序） | 同上 |
| `hostname -i`、`hostname -f` | 向 DNS 服务器解析本机名 | `crates/pi-builtins/src/hostname.rs` |
| `lsof -i @主机名` | 主机名不在 hosts 文件里时，向 DNS 服务器正向解析 | `crates/pi-builtins/src/lsof.rs` |

源码里其余用到联网 API 的文件都不连外部：

| 源码 | 实际做什么 |
| --- | --- |
| `crates/pi-shell/src/sys/socket.rs`、`bash/socket.rs`、`bash/vm/builtins/zsh_mod_zftp.rs` | zsh 的 `ztcp`、`zftp`、`zsocket`。只在 Unix 上编译，Windows 版没有；bash 的 `/dev/tcp` 没有实现 |
| `crates/pi-shell/src/sys/pump.rs`、`sys/pump/os.rs`、`crates/pi-builtins/src/host.rs` | 本机进程之间的 socketpair（Unix）；Windows 上用管道和命名管道 |
| `crates/pi-builtins/src/cp.rs`、`rsync/tree/sys.rs` | 复制 Unix 域 socket 这种特殊文件（Unix） |
| `crates/pi-builtins/src/lsof/linux.rs` | 解析 `/proc/net` 里的地址（Linux） |
| `crates/pi-builtins/src/rsync/daemon.rs` | rsync 守护进程协议的客户端，走上面的 tcp 传输；文件里直接用联网 API 的只有测试代码（本机 127.0.0.1） |
| `crates/pi-builtins/src/rsync/operands.rs` | 只是错误信息里的 `getaddrinfo` 字样 |

依赖：`Cargo.lock` 里 331 个包，除了 11 个仓库自己的 crate，其余 320 个都来自 crates.io（`deny.toml` 也禁止其他来源和 git 依赖）。没有 HTTP 客户端或 TLS 库（reqwest、hyper、ureq、curl、rustls、native-tls、openssl 都没有）。能联网的底层库只有 `tokio`（开了 `net` 特性，但源码里没有用 `tokio::net`）、`mio`、`socket2`，以及只在 FreeBSD、OpenBSD 上用的 `dns-lookup`；rsync 直接调系统的 socket API。构建脚本只有 `crates/pi-shell/build.rs`，读本地的 toml 规则文件，不联网；pcre2、oniguruma、zstd 的 C 代码由各自 crate 自带的源码编译。

以上经人工评审。`test/policy/egress_policy_test.dart` 据此检查：`third_party/` 的 `.rs`、`.toml` 里没有发布方域名；`Cargo.lock` 只有 crates.io 来源，包名都在 `test/policy/bash_exe_crates.txt` 里；用到联网 API 的 Rust 源码文件（测试代码除外）都在上面两张表里。升级后出现新的 crate 或新的联网文件，测试会失败：先在这里写明它做什么，经人工评审后再加进清单。

## 已知未处理

- **macOS 公证未验证。** 安装包里现在带有 macOS 版的远程服务端可执行文件（`Contents/Resources/remote/`），`tool/build_macos.dart` 的签名步骤没有单独签它们，提交苹果公证时可能被拒。本机自用（临时签名）不受影响。
- 原生层里渠道版登录窗口的代码还在（`macos/Runner/LoginWindow.swift`、`windows/runner/login_window.cpp`、`linux/runner/login_window.cc`）。Dart 侧已无人调用，属于死代码；删除它要改各平台工程文件，需在对应平台上构建验证。
- `lib/l10n/*.arb` 里还留有已删功能的文案（更新、手机、渠道等），不影响行为。
- `site/`、`site-worker/`、`wrangler.jsonc`、`release-notes/` 是上游官网的源码，不进应用，未改动。
- `README*.md` 仍是上游的介绍，里面提到的自动更新、手机连接等在本分支不存在。
