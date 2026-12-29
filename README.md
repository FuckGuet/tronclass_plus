# TronClass Plus

[![Latest Release](https://img.shields.io/github/v/release/FuckGuet/tronclass_plus?color=00BBBD&label=Release)](https://github.com/FuckGuet/tronclass_plus/releases/latest)
[![CI](https://github.com/FuckGuet/tronclass_plus/actions/workflows/ci.yaml/badge.svg)](https://github.com/FuckGuet/tronclass_plus/actions/workflows/ci.yaml)
[![Flutter](https://img.shields.io/badge/Flutter-3.47%2B-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Desktop%20%7C%20Web-4CAF50)](#下载与安装选型)

TronClass Plus 是非官方的畅课（TronClass）全功能原生客户端 + Plus 增强工具集，主打签到、雷达点名、二维码签到、课程学习与多账号管理，支持 Android / iOS / macOS / Windows / Web。

最初为桂林电子科技大学（GUET）编写，现在**所有使用畅课的高校均可使用**：内置学校检索，选中后自动按该校的认证方式登录；桂电免网页直登通道（含短信二次验证一步自动直登）依然保留。

---

## 下载与安装选型

前往 **[GitHub Releases](https://github.com/FuckGuet/tronclass_plus/releases)** 下载对应安装包：

| 安装包 | 参考体积 | 适用设备 |
| --- | --- | --- |
| `tronclass-android-v*-arm64-v8a.apk` | ~33 MB | **绝大多数现代 Android 手机首选** |
| `tronclass-android-v*-armeabi-v7a.apk` | ~32 MB | 较老的 32 位 ARM Android 手机 |
| `tronclass-android-v*-x86_64.apk` | ~33 MB | Android 模拟器 / x86 平板 |
| `tronclass-android-v*-universal.apk` | ~64 MB | 全架构通用兼容包（不确定架构时可选） |

> **提示**：自 **`2.0.6`** 起已启用固定正式签名密钥，支持在应用内直接**无损覆盖升级**，无需卸载重装，账号、会话与离线数据均完整保留。

---

## 核心功能

### 经典 Plus 增强能力
- **多学校支持**：搜学校 ➜ 选学校 ➜ 登录。接口地址、通知地址、身份认证配置全部跟随所选学校动态切换。
- **双通道登录分流**：
  - 有统一身份认证的学校：打开该校登录页（支持账号密码、短信、扫码、企业微信等）；浮现**可拖动的账号密码卡片**，支持一键复制与**启发式自动填充**（避开验证码/搜索框，只填不提交）。
  - 公有云学校：直接提交账号密码，如需验证码则弹出图形验证码框（点击图片可刷新）。
  - **桂电免网页直登**：保留原生 CAS 直登通道，支持图形验证码与**短信二次验证一步自动直登**（验证后自动清理陈旧 `JSESSIONID`/`route`、保留 `CASTGC` 与信任设备指纹），异常时可一键平滑回退网页登录。
- **多账号管理**：会话按「学校 + 账号」隔离，登录态有效时**直接秒切、无需重登**；展示姓名、学号、所属学校、登录方式与登录态。
- **加密备份**：一键导出 / 导入全部数据（账号、会话、Cookie）。密码经 PBKDF2-HMAC-SHA256（12 万次迭代）派生密钥，AES-256-CBC 加密并附 HMAC 校验（先验后解）。
- **雷达 / 二维码 / 数字签到**：基于 `wxscan_live`（Rust `wechat_qrcode` 实现）的高灵敏扫码、雷达动画重试提示与数字码快速输入。
- **地图定位**：MapLibre 矢量地图（OpenFreeMap / OpenStreetMap），支持逆地理编码与 WGS84 ➜ GCJ-02 自动转换。
- **TronClass Web 门户**：内置 WebView 同步 Cookie、验证码弹窗、桌面/移动 UA 切换与缓存清理。

### 统一原生畅课 2.17.0 壳层
- **统一四栏原生壳层（首页 / 课程 / 通知 / 我的）**：还原 58dp 底部导航栏、红点角标与返回栈体验，直连全部 Plus 签到、切号与备份入口。
- **焕新首页**：顶栏展示学校、问候语、签到历史与切号入口；双渐变「扫码 / 签到」卡片自带进行中签到角标与实时提醒条；内置学校公告轮播、`我的课表 / 全部待办 / 加入课程 / 签到记录` 快捷入口、最近访问课程与待办清单。
- **课程列表与筛选**：按学年、学期、状态筛选课程，支持搜索与扫码/输入码加入课程。
- **1:1 服务端驱动课程导航矩阵**：课程详情页由 `GET /api/courses/:id/nav-setting` 动态驱动三分组四列圆标按钮（`课程信息` / `课件活动` / `教学成果`），按原版移动端白名单过滤不支持的扩展项。
- **21 个原生业务子页面**：覆盖章节、公告、课程信息/大纲、班级成员、课件、作业（合并提交状态与原生附件下载）、测试（`subjects-summary` 与交卷记录）、讨论版块与发帖回复、互动统一时间线、原生投票（提交与结果柱状进度条）、原生课堂反馈、互动参与明细、点名记录、问卷、直录播、练习本、课堂报告、分组学习、加权成绩明细、学习分析、课堂表现。
- **课件阅读进度同步与批量上报**：打开详情、外链、下载保存课件/附件时调用 `POST /api/course/activities-read/:id`（下载附带 `upload_id`）同步完成态；课件页内置面向本地调试的「批量上报」模式。
- **原生 SAF 头像上传与资料编辑**：复用 `tronclass/storage_access` SAF 通道新增 `openImage`，实现头像预览上传、姓名/邮箱/手机号编辑及学号/院系/角色展示。
- **通知中心升级**：新增「签到」分类胶囊与学校公告入口，点击签到通知直达 Plus 签到页。
- **内置离线引擎纯兜底化**：仅在右上角菜单提供少数复杂场景的兜底视图。

### 2.0.10 最新增强特性
- **应用内下载管理与一键转发**：「我的下载」集中管理课件、作业附件、公告附件，支持搜索、按类型筛选、单文件与多选批量一键转发给 **QQ / 微信 / WPS** 及另存到设备。
- **应用内直接更新（国内多节点加速 + 系统后台保活）**：
  - 每次冷启动自动静默检测：多镜像并发竞速拉取 Release 的 `latest.json` 清单（6s 超时，命中即取消其余请求），告别 GitHub API 限流，并在全部失败时平滑回退到 GitHub API。
  - 下载前自动发起 `Range: bytes=0-0` 并发测速，优选最快的国内加速节点（`ghfast.top` / `gh-proxy.com` / `hk.gh-proxy.com` / `ghproxy.net` / GitHub 直连）；失败节点自动加入黑名单，重试自动切换。
  - Android 端接入原生 `DownloadManager` 后台托管下载：支持通知栏实时进度、收起弹窗「后台下载」与任务持久化（切后台、锁屏、App 被杀重启后均可无缝续接或直接触发安装），安装前经目录白名单与包名校验。
- **校园高频体验增强**：课表离线缓存（弱网/断网秒开）、成绩变动顶部高亮提醒、本地签到历史记录、全界面深色模式完整适配。
- **安全与稳定性加固**：
  - **Android Keystore 硬件级密钥封装**：零插件通过原生通道实现 AES-256-GCM 主密钥封装，保护本地账号凭据密文。
  - **桂电 CAS 认证加固**：ASCII IV、登录前清理 `JSESSIONID`/`route` 并保留 `CASTGC` 与信任设备指纹、401/取消验证码即时止损防风控、短信二次验证一步直登 + 网页兜底。
  - **本地离线引擎安全防护**：同源 CORS 拦截与 10 分钟空闲自动回收。
  - **SAF 文件大小预检**：读取流带上限校验，防止大文件 OOM。
  - **全仓零死代码 & 零 `analyze` 警告**：移除零引用的 `lib/http/proxy/`（彻底清除 `badCertificateCallback` 遗留），清零全仓 `error / warning / info`。

---

## 关于设备标识

请求头里的机型、系统版本、build 号以及签到用的 `deviceId`，都是**每个账号首次使用时随机生成一次、之后固定**，不读取本机任何真实设备信息：同一个账号始终表现为同一台设备，不同账号之间也看不出关联。

---

## 踩坑记录与零插件原生通道实践

- **扫码用 [wxscan](https://github.com/wilinz/wxscan)（`wxscan_live`）**：CNN 检测 + 超分的 `wechat_qrcode` Rust 实现，小码、远码都能读。需本机安装 `rustup`（首次构建由 build hook 编译 Rust 并拉取 TFLite 库）；CNN 权重位于 `assets/models/`（来自 [wxscan-weights](https://github.com/wilinz/wxscan-weights)）。
- **AGP 9 下避免引入冲突的文件/加密插件**：`file_picker`、`file_selector` 等 Android 端要求 `android.builtInKotlin=true`，而工程内部分插件仍自行 apply KGP，开启会连锁失败。
- **零插件原生通道统一实践**：在 `MainActivity.kt` 中零第三方原生插件自建三条干净的 MethodChannel：
  - `tronclass/storage_access`：基于系统 SAF 实现 `openDocument`、`openImage`、`createDocument`（带文件大小预检，无需存储权限）。
  - `tronclass/secure_keystore`：基于 `AndroidKeyStore` 实现 AES-256-GCM `wrapKey` / `unwrapKey` 硬件级主密钥封装。
  - `tronclass/app_update`：获取版本与 ABI、安装未知应用权限引导、原生 `DownloadManager` 后台下载托管（`startBackgroundDownload` / `queryDownloadStatus` / `cancelBackgroundDownload`）以及独立 `FileProvider` 白名单 + 包名校验安装器。
- **提示别用 `Get.snackbar`**：它会往路由栈里压一层，紧跟其后的 `Get.back()` 弹掉的是提示而不是页面，导致「登录成功却一动不动」。本项目统一使用 `fluttertoast`。

---

## 开发、测试与 CI/CD

1. 安装 Flutter 3.47.0+（建议 fvm 管理），并确保 `rustup` 在 `PATH` 中。
2. 执行 `flutter pub get` 拉取依赖。
3. 运行应用：`flutter run -d android` / `-d ios` / `-d macos` / `-d windows` / `-d chrome`。
4. 质量校验：`flutter analyze` 与 `flutter test`。

### CI 门禁与自动发布
- **严格 CI 门禁（`.github/workflows/ci.yaml`）**：每次推送 `main` 与 PR 均执行严格 `flutter analyze`（**0 error / 0 warning / 0 info**）与全部 **15** 套单元/组件测试。
- **Android 自动发版（`.github/workflows/release_android.yaml`）**：推送版本 Tag 后自动构建 `arm64-v8a` / `armeabi-v7a` / `x86_64` / `universal` 四个 APK，使用固定密钥签名，并自动基于上一个 Tag 生成 `latest.json` 更新清单上传至 GitHub Release。
  - Release 正式签名需在仓库 Secrets 中配置以下 3 项：`ANDROID_KEY_BASE64`、`ANDROID_KS_PASS`、`ANDROID_KEY_ALIAS`（未配置时会回退生成临时自签名密钥）。

---

## 依赖栈

- Flutter + GetX 状态管理
- `webview_flutter` / `maplibre_gl` / `geolocator` / `geocoding`
- `encrypt` / `pointycastle` / `get_storage`
- `wxscan_live` 扫码（`wechat_qrcode` 的 Rust 实现）
- `dio`、`share_plus`、`permission_handler`、`url_launcher` 等

---

## TODO

1. 公有云学校（账号密码直登路径）缺真实账号验证，目前已完成静态分析与联调准备。
2. 同一域名下多所公有云学校切换时，服务端是否接受各自留存的会话仍需实测。

---

## 截图

### 统一原生版预览（按最新 Flutter 代码渲染，使用示例占位数据）

| 统一首页（扫码/签到 + 实时提醒） | 课程列表与筛选 |
| --- | --- |
| ![Home](screenshot/preview_home.png) | ![Courses](screenshot/preview_courses.png) |
| 课程导航矩阵（1:1 服务端 `nav-setting`） | 课件管理与本地批量上报 |
| ![Course Nav](screenshot/preview_course_nav.png) | ![Courseware](screenshot/preview_courseware.png) |
| 互动统一时间线与原生投票 | 「我的」与 Plus 工具集 |
| ![Interactions](screenshot/preview_interactions.png) | ![Profile](screenshot/preview_profile.png) |

### 经典 Plus 签到与定位页

| 雷达点名助手 | 地图定位选择器 |
| --- | --- |
| ![Radar](screenshot/Screenshot_20251113_023442.png) | ![Map](screenshot/Screenshot_20251113_031906.png) |

---

## English

TronClass Plus is an unofficial Flutter client for TronClass that brings together fast classroom check-ins, radar/QR/number rollcalls, a full native course experience, and multi-account management across Android, iOS, macOS, Windows, and Web.

Originally built for Guilin University of Electronic Technology (GUET), it **supports any school running TronClass**: search for your school, pick it, and sign in via that school's own flow. The direct password sign-in shortcut for GUET (with one-step SMS MFA recovery) is still preserved.

### Download & APK Selection

Download from **[GitHub Releases](https://github.com/FuckGuet/tronclass_plus/releases)**:

| APK | Approx. Size | Best For |
| --- | --- | --- |
| `tronclass-android-v*-arm64-v8a.apk` | ~33 MB | **Most modern Android phones (recommended)** |
| `tronclass-android-v*-armeabi-v7a.apk` | ~32 MB | Older 32-bit ARM Android phones |
| `tronclass-android-v*-x86_64.apk` | ~33 MB | Android emulators / x86 tablets |
| `tronclass-android-v*-universal.apk` | ~64 MB | Universal fallback package |

Starting from **`2.0.6`**, releases are signed with a persistent release keystore, so in-app upgrades install cleanly over previous versions without losing accounts or cached data.

### Key Features

- **Any School & Dual Sign-In Paths** – Built-in school search. Schools with a unified identity provider open their native login page with a draggable credential card and heuristic autofill; shared-cloud schools use direct password + captcha sign-in; GUET retains direct CAS login with automatic stale-cookie cleanup (`JSESSIONID`/`route`) while preserving `CASTGC` and trusted device fingerprints, plus one-step SMS MFA login and web fallback.
- **Multi-Account Switcher & Encrypted Backup** – Isolated per *school + account* sessions. Export/import everything using PBKDF2-HMAC-SHA256 (120k iterations) + AES-256-CBC + HMAC-verified backups.
- **Radar, QR & Number Rollcalls + Map Picker** – `wxscan_live` (Rust `wechat_qrcode`) scanner, radar retry assistant, MapLibre vector picker (OpenFreeMap / OSM) with reverse geocoding and WGS84 ➜ GCJ-02 conversion.
- **Unified Native TronClass 2.17.0 Shell** – 4-tab native shell (Home, Courses, Notifications, Profile), server-driven course navigation grid (`nav-setting`), and 21 native business sub-pages including courseware (`activities-read` sync + batch testing tool), homework, exams, forums, interactions, voting, feedback, rollcall records, scores, analytics, and performance.
- **In-App Downloads & One-Tap Share** – Centralized "My Downloads" manager for courseware, homework attachments, and bulletin files with search, category filters, and single/batch sharing to **QQ / WeChat / WPS** or saving to device.
- **In-App Self-Updater (Multi-Mirror Racing + Background Download)** – Silent check on every cold launch by racing mirrors for `latest.json` (with GitHub API fallback). Automatically probes mirrors (`Range: bytes=0-0`) to select the fastest endpoint, tracks failed nodes for automatic failover, and delegates downloads to Android's native `DownloadManager` with persistent task resumption across app restarts and strict path + package-name verification before installation.
- **Campus Productivity & Dark Mode** – Offline timetable cache, score change highlights, local rollcall history, and full dark theme support.
- **Security & Stability** – Hardware-backed **Android Keystore** (AES-256-GCM) key wrapping via native channel, local offline engine same-origin CORS guard with 10-minute idle shutdown, SAF stream size limits against OOM, removal of dead `lib/http/proxy/` (`badCertificateCallback`), and zero `flutter analyze` issues enforced in CI.

### About Device Identifiers

The device model, OS version, build number in headers, and check-in `deviceId` are **randomly generated once per account and then kept stable**. Nothing is read from the physical device.

### Getting Started

1. Install Flutter 3.47.0+ (fvm recommended) and ensure `rustup` is in `PATH`.
2. Run `flutter pub get`.
3. Launch with `flutter run -d android` / `-d ios` / `-d macos` / `-d windows` / `-d chrome`.
4. Verify with `flutter analyze` and `flutter test`.

### Project Structure

```text
lib/
├── auth/                    # Login, multi-account switcher, CAS/WebView flows, Keystore wrapper
│   ├── generic_login.dart        # Unified IdP WebView flow (code -> token -> session)
│   ├── public_login.dart         # Direct password + captcha flow
│   ├── login_session.dart        # Shared session finalization & error translation
│   ├── credential_card.dart      # Draggable copy/autofill credential overlay
│   ├── autofill_script.dart      # Heuristic form autofill script
│   ├── secure_key_wrapper.dart   # Android Keystore AES-256-GCM key wrapping
│   └── org_search_page.dart      # School search page
├── data/                    # Networking, services, storage & encrypted backup
│   ├── changke_client.dart       # Per school+account isolated Dio & CookieJar
│   ├── org_store.dart            # Selected school config
│   ├── user_agent.dart           # Per-account stable device profile & headers
│   └── backup/                   # Encrypted backup + SAF channel bridge
├── full/                    # Unified native TronClass 2.17.0 shell & 21 sub-pages
│   ├── config/                   # Plus rollcall bridge & feature config
│   ├── data/
│   │   ├── api/                  # Modularized TronClass API services
│   │   ├── models/               # Defensive data models
│   │   ├── downloaded_files_storage.dart  # Local downloads index & metadata
│   │   ├── timetable_cache_storage.dart   # Offline timetable cache
│   │   └── score_snapshot_storage.dart    # Score diff snapshot storage
│   ├── engine/                   # Offline JS engine fallback (CORS + idle GC)
│   ├── pages/
│   │   ├── course/               # Course detail sub-pages (21 native modules)
│   │   └── ...                   # 4 tabs, downloads manager, timetable, todos, profile
│   ├── theme/                    # Light/dark TronClass color tokens & widgets
│   └── widgets/                  # Rich HTML rendering & shared components
├── tronclass/               # Classic Plus features (radar, QR, number rollcall, history)
├── update/                  # Multi-mirror latest.json racing, probing & DownloadManager updater
│   ├── app_update_service.dart
│   └── app_update_dialog.dart
├── utils/                   # Coordinate conversion & helpers
└── webview/                 # Cookie-synced WebView portal
test/                        # 15 unit & widget test suites
```

### CI/CD

- **CI (`.github/workflows/ci.yaml`)**: Strict `flutter analyze` (0 errors / 0 warnings / 0 infos) and all 15 test suites on `main` pushes and pull requests.
- **Release (`.github/workflows/release_android.yaml`)**: Builds signed `arm64-v8a`, `armeabi-v7a`, `x86_64`, and `universal` APKs plus `latest.json` on version tags. Configure repository secrets `ANDROID_KEY_BASE64`, `ANDROID_KS_PASS`, and `ANDROID_KEY_ALIAS` for persistent signing.

---

欢迎 Issue / PR 交流改进，祝使用愉快!
