# 架构与模块设计

## 1. 总体分层架构

EchoNote 采用 **单向数据流 + 本地 SQLite 单一数据源（Local-First）** 架构，零服务端依赖即可独立运行。

```mermaid
flowchart TD
    subgraph UI["UI 展示层 (lib/ui/)"]
        LIB["LibraryScreen\n录音库首页"]
        REC["RecordingScreen\n纯黑实况录音岛"]
        DET["DetailScreen\n转写/摘要/播控详情"]
        SET["SettingsScreen\n外部 API / 本机模型分离设置"]
        CTRL["AppController\nChangeNotifier + 局部 ValueNotifier"]
    end

    subgraph DATA["核心服务与数据层 (lib/data/)"]
        REPO["RecordingRepository\nSQLite 单一数据源"]
        SEGREC["SegmentedRecorderService\n自动分段防丢录音"]
        PLAY["SegmentPlayerService\n多段无缝回放"]
        WAV["WavMerger\n纯 Dart 流式无损拼接"]
        ASR["AsrProvider 插件层\n豆包 2.0 / 小米 MiMo / OpenAI"]
        LLM["LlmSummaryService\n前缀缓存优化 AI 纪要"]
        CONN["ApiConnectivityService\n实时接口连通测试"]
        EXP["ExportService\nWAV/M4A/MD/TXT/SRT"]
        CONF["SettingsService\nEncrypted SecureStorage + Prefs"]
    end

    subgraph NATIVE["原生平台能力"]
        AND["Android Kotlin\nRecordingForegroundService\nFOREGROUND_SERVICE_TYPE_MICROPHONE\n+ PARTIAL_WAKE_LOCK"]
        IOS["iOS Native\nUIBackgroundModes: audio\n+ AVAudioSession 打断保护"]
    end

    LIB & REC & DET & SET --> CTRL
    CTRL --> REPO & SEGREC & PLAY & ASR & LLM & CONN & EXP & CONF
    SEGREC --> REPO
    SEGREC --> AND & IOS
    ASR --> WAV
    EXP --> WAV
```

---

## 2. 目录与模块职责映射

| 路径 | 职责 | 关键文件 |
| --- | --- | --- |
| `mobile/lib/domain/models/` | 纯 Dart 不可变业务模型与枚举，无 Flutter/IO 依赖 | `recording.dart`（Recording / AudioSegment / Bookmark / TranscriptUtterance）、`app_settings.dart` |
| `mobile/lib/data/repositories/` | SQLite 建表、CRUD、启动时异常中断录音自动恢复 | `recording_repository.dart` |
| `mobile/lib/data/services/` | 核心基础设施服务 | `segmented_recorder_service.dart`、`segment_player_service.dart`、`wav_merger.dart`、`settings_service.dart`、`api_connectivity_service.dart`、`export_service.dart`、`foreground_recording_service.dart` |
| `mobile/lib/data/services/asr/` | 插件化语音转文字适配器 | `asr_provider.dart`、`doubao_asr_provider.dart`、`mimo_asr_provider.dart`、`openai_asr_provider.dart` |
| `mobile/lib/data/services/llm/` | 大模型纪要与上下文前缀缓存 | `llm_summary_service.dart` |
| `mobile/lib/ui/core/` | 设计系统 Tokens、纯黑胶囊组件、全局控制器 | `design_tokens.dart`、`island_widgets.dart`、`app_controller.dart` |
| `mobile/lib/ui/features/` | 四大核心界面（高内聚按功能划分） | `library/`、`recording/`、`detail/`、`settings/` |
| `mobile/android/app/src/main/kotlin/` | 原生 Kotlin 麦克风前台保活服务与电池白名单桥接 | `RecordingForegroundService.kt`、`MainActivity.kt` |
| `mobile/ios/Runner/` | iOS 后台录音与麦克风权限声明 | `Info.plist` |

---

## 3. 防中断长时间录音与崩溃恢复

### 3.1 自动分段落盘机制

长时间录音（1~3 小时会议/访谈）最大的风险不是录音本身，而是系统杀后台、电量耗尽或应用异常导致整段音频头部未封口而损坏。EchoNote 采用 **周期自动封口分段** 策略：

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Starting: 点击录音（先跳转界面，再异步起麦）
    Starting --> Recording: 启动前台服务 + 创建 seg_0001
    Recording --> RollingOver: 达到分段阈值 (3 / 5 / 10 分钟)
    RollingOver --> Recording: 封口当前分片 -> 写 SQLite -> 立刻开启 seg_000N
    Recording --> Paused: 暂停录制（封口当前分片落盘）
    Paused --> Recording: 继续录制（新开分片）
    Recording --> Completed: 点击结束 -> 封口末片 -> 停止前台服务
    Paused --> Completed: 点击结束 -> 停止前台服务
    Recording --> CrashRecovered: 进程意外中止后重启 App
    CrashRecovered --> Completed: 启动扫描未封口录音 -> 按磁盘实存分片估算时长并恢复
```

- **音频格式**：默认 `WAV 16kHz 16-bit Mono`（约 1.9 MB/分钟，豆包/MiMo 零转码直传）；可选 `M4A (AAC)` 省空间模式。
- **纯 Dart 流式 WAV 合并（`WavMerger`）**：导出或大批量上传时通过流式读取 PCM 数据并重写 44 字节 RIFF Header 完成无损拼接，无需打包 FFmpeg。

### 3.2 平台原生保活要点

- **Android**：
  - `RecordingForegroundService.kt` 声明 `FOREGROUND_SERVICE_TYPE_MICROPHONE` 通知栏保活 + `PARTIAL_WAKE_LOCK` 防止锁屏 CPU 休眠，捕获 Android 14+ 权限变更可能触发的 `SecurityException`。
  - 通过 `MethodChannel('com.echonote/foreground_service')` 提供电池优化白名单检测与一键跳转（针对 Flyme / MIUI / ColorOS 等激进后台策略）。
  - **关键避坑**：Android 端不额外抢占 `AudioSession.setActive(true)`，避免与 `record_android` 内部焦点管理冲突导致 `onAudioFocusChange(-1)`；仅在 iOS 启用 `AudioSession` 精细打断处理。
- **iOS**：
  - `Info.plist` 声明 `NSMicrophoneUsageDescription` 与 `UIBackgroundModes: [audio]`，由 `AVAudioSession` 维持锁屏录音并响应来电/系统中断。

---

## 4. 高性能与低重绘设计

为保证低端机与长文本场景下同样丝滑，UI 刷新严格区分**低频结构状态**与**高频实时状态**：

| 状态类型 | 更新频率 | 机制 | 影响范围 |
| --- | --- | --- | --- |
| 录音列表、设置、转写文稿、摘要、录音阶段 | 低频（事件触发） | `AppController` (`ChangeNotifier`) | 对应页面框架 |
| 麦克风实时电平 `levelNotifier` / `dbNotifier` | ~85ms | `ValueNotifier<double>` + `ValueListenableBuilder` | 仅重绘中间电平刻度条与 dB 胶囊 |
| 录音计时器 `elapsedMsNotifier` | 200ms~1s | `ValueNotifier<int>` + `ValueListenableBuilder` | 仅重绘等宽数字计时器 |
| 音频播放进度 `positionMsNotifier` | 200ms | `ValueNotifier<int>` + `ValueListenableBuilder` | 仅重绘微刻度进度条与当前高亮句 |

- **交互响应优化**：点击首页录音按钮时立即切换至 `RecordingScreen` 渲染实况胶囊，麦克风初始化在后台异步完成，消除冷启动冻结感。
- **无跳动提示**：录音中点击「打点」在实况胶囊内部通过固定高度交叉淡入展示已打点状态，避免底部 `SnackBar` 遮挡按钮或引起页面抖动。

---

## 5. 本地数据模型（SQLite）

核心 4 张关联表均支持外键级联删除：

- `recordings`：主记录（标题、创建/更新时间、总时长、格式、状态、分片数、AI 摘要、说话人自定义映射 JSON）
- `audio_segments`：音频分片（序号、本地路径、分片时长、文件字节数）
- `bookmarks`：重点打点（毫秒偏移、备注文本）
- `transcript_utterances`：转写分句（序号、起止毫秒、说话人 ID、文本）

本地密钥不进入 SQLite，全部交由 `SettingsService` 存入系统加密存储（`FlutterSecureStorage`：Android Keystore / iOS Keychain）。
