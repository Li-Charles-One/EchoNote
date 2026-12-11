# EchoNote

<p align="center">
  <strong>极简高颜值、高内聚轻量的跨平台长时间录音 & AI 语音转写 App（Android & iOS）</strong><br/>
  浅色极简舞台 + 纯黑实况胶囊（Obsidian Island） · 分段防丢长录音 · 外部 API 与本机模型分离
</p>

---

## 界面预览

<p align="center">
  <img src="docs/screenshots/01-library.png" width="22%" alt="录音库首页" />
  <img src="docs/screenshots/02-recording-island.png" width="22%" alt="纯黑实况录音岛" />
  <img src="docs/screenshots/03-detail-player.png" width="22%" alt="转写与播控详情页" />
  <img src="docs/screenshots/04-settings-api.png" width="22%" alt="外部 API 与本机模型分离设置" />
</p>

## 核心特性

- **防中断、防丢数据的长时间录音**
  - **自动分段实时落盘**：每 `3 / 5 / 10` 分钟自动封口保存独立音频分片并即时写入本地 SQLite，即便手机断电或闪退也不丢前序录音，重启自动恢复。
  - **Android 后台保活**：内置原生 Kotlin `RecordingForegroundService`（`FOREGROUND_SERVICE_TYPE_MICROPHONE` + `PARTIAL_WAKE_LOCK` + 电池优化白名单快捷入口），不依赖臃肿第三方保活插件。
  - **iOS 后台录音**：配置 `UIBackgroundModes: audio` 与 `AVAudioSession` 通话/系统打断保护，锁屏持续稳定录制。
  - **录音中一键打点**：随时记录精确毫秒重点时刻并可即时编辑备注。
- **外部 API 与本机离线模型清晰分离（插件化 `AsrProvider`）**
  - **豆包录音文件识别 2.0（`volc.seedasr.auc`）**：原生支持中文超长音频与**双通道说话人区分校准**，WAV 16kHz 零转码直传。
  - **小米 MiMo（`mimo-v2.5-asr` + `mimo-v2.6-flash / pro`）**：支持极速中文语音识别，并支持官方与 CN 套餐双线路一键切换、同 Key 一键复用到 AI 纪要大模型。
  - **OpenAI 兼容接口**：支持自定义 `Base URL`、`API Key` 与模型名（`whisper-1` / `gpt-4o-transcribe` / `gpt-4o-transcribe-diarize` / 任意兼容中转站）。
  - **实时「测试连接」**：设置页一键检测接口连通与鉴权状态；所有 API Key 仅通过系统加密存储保存在用户设备本地，绝不写入安装包或源码。
  - **本机离线模型独立预留**：界面与架构层面与云端 API 完全隔离，后续可零耦合按需接入 SenseVoice / Whisper 离线模型。
- **AI 纪要（前缀缓存优化）、点字跳听与多格式导出**
  - 内置 **DeepSeek**、**小米 MiMo（Flash / Pro）** 与任意 OpenAI 兼容大模型一键预设，提供 **会议纪要 / 核心摘要 / 访谈观点 / 口语润色** 四套模板，支持点击摘要中的 `[MM:SS]` 时间戳直跳音频。
  - **上下文前缀缓存优化**：将不可变的系统提示词与完整转写原文固定置于 `system` 消息前缀，仅在 `user` 消息中传入动态模板与打点；实测同一录音切换模板时，**DeepSeek (`prompt_cache_hit_tokens`)** 与 **小米 MiMo (`prompt_tokens_details.cached_tokens`)** 均可高比例命中缓存（MiMo 实测高达 99%），并在界面即时展示命中 Token 数。
  - 说话人全局重命名、多段音频无缝合并回放、`0.75× ~ 2.0×` 倍速、`±15s` 快进快退、微刻度进度条拖拽与打点定位。
  - 一键系统分享导出 **`WAV / M4A` 音频**、**`Markdown (.md)`**、**`TXT (.txt)`** 与 **`SRT 字幕 (.srt)`**。
- **轻量高性能架构**
  - 纯原生 Flutter `ChangeNotifier` + 局部 `ValueNotifier` 刷新（录音电平、计时器、播控进度局部更新，零整页无效重绘）；
  - 纯 Dart 流式 WAV 无损拼接器（不打包几十 MB 的 FFmpeg 二进制），纯 `arm64-v8a` Release APK 仅 **~18.7 MB**。

## 目录结构

```text
.
├── DESIGN.md                 # Obsidian Island 视觉与交互设计规范（Contract v1）
├── design-refs/              # 视觉基准概念参考图
├── docs/
│   ├── screenshots/          # 真机/模拟器实测界面截图
│   └── wiki/                 # 开发 Wiki（架构、AI 引擎与缓存、路线图、安全红线）
└── mobile/                   # Flutter 跨平台客户端 (Android & iOS)
    ├── android/              # 原生 Kotlin 前台麦克风保活服务与权限配置
    ├── ios/                  # iOS 后台音频与麦克风权限配置
    ├── lib/
    │   ├── domain/models/    # 录音、分片、打点、转写、设置数据模型
    │   ├── data/
    │   │   ├── repositories/ # 本地 SQLite 单一数据源
    │   │   └── services/     # 分段录音、无缝播放、WAV 拼接、豆包/MiMo/OpenAI ASR、缓存优化 LLM、导出
    │   └── ui/
    │       ├── core/         # Obsidian Island 设计 Tokens 与通用胶囊组件
    │       └── features/     # library / recording / detail / settings 四大界面
    └── test/                 # WAV 拼接、多格式导出与胶囊组件自动化测试
```

## 开发 Wiki

完整的系统架构、插件化 ASR / 前缀缓存原理、演进路线图与零密钥发版审计规范详见 [docs/wiki/README.md](docs/wiki/README.md)：

- [架构与模块设计](docs/wiki/architecture.md)
- [AI 引擎与缓存设计](docs/wiki/ai-providers-and-caching.md)
- [目标与演进路线图](docs/wiki/roadmap.md)
- [开发、构建与安全红线](docs/wiki/development-and-security.md)

## 快速构建

前置环境：Flutter 3.24+（实测 3.50.1 / Dart 3.14）、OpenJDK 17/21、Android SDK（编 Android）或 Xcode + CocoaPods（编 iOS）。

### Android（推荐纯 `arm64-v8a` 轻量包）

```bash
cd mobile
flutter pub get
flutter test
flutter build apk --release --target-platform android-arm64
```

生成产物位于 `mobile/build/app/outputs/flutter-apk/app-release.apk`。也可直接在 [Releases](../../releases) 下载纯净版 APK（不含任何预设密钥）。

### iOS

```bash
cd mobile
flutter pub get
cd ios && pod install && cd ..
flutter build ios --release
```

或在 macOS 上用 Xcode 打开 `mobile/ios/Runner.xcworkspace`，选择你的签名团队后直接运行到 iPhone / iPad。

## 隐私与安全

- 所有录音文件、打点、转写文稿与摘要默认 **100% 存储在用户设备本地**。
- 所有外部 API Key 仅由用户在设备「设置」页手动填入并加密保存于系统安全存储中；源码与官方 Release 安装包中**不包含任何 API Key**。

## License

[MIT](LICENSE)
