# AI 引擎与上下文缓存设计

## 1. 外部云端 API 与本机离线模型的严格隔离

产品交互与底层架构均强制分离两套转写模式（`TranscriptionMode`）：

- **`cloudApi`（外部 API）**：联网调用用户自备的云端语音识别与大模型接口；设置页顶部独立胶囊切换，实时显示各引擎配置绿点与「测试连接」结果。
- **`localModel`（本机模型）**：完全不联网、音频不出设备、无 API 费用；目前作为独立隔离标签页预留，确保用户清晰感知“是否联网”，后续下载并运行端侧模型时与云端代码零耦合。

---

## 2. 插件化语音转文字（`AsrProvider`）

所有外部 ASR 引擎实现同一极简接口 `AsrProvider`（位于 `mobile/lib/data/services/asr/asr_provider.dart`）：

```dart
abstract interface class AsrProvider {
  String get id;
  String get displayName;

  Future<List<AsrUtteranceDraft>> transcribe({
    required Recording recording,
    required AppSettings settings,
    AsrProgressCallback? onProgress,
  });
}
```

### 2.1 已接入三路外部 ASR 对比与协议规范

| 引擎 | 实现类 | 协议特点与关键约束 | 说话人区分 | 适用场景 |
| --- | --- | --- | --- | --- |
| **豆包 2.0** (`volc.seedasr.auc`) | `DoubaoAsrProvider` | `POST /api/v3/auc/bigmodel/{submit,query}`，鉴权头 `X-Api-Key` + `X-Api-Resource-Id: volc.seedasr.auc`；单批内联 base64 最大 100 MB（~35 分钟 16kHz WAV）；内置**双通道说话人校准**（Pass 1 高精度文本 + Pass 2 `ssd_version: "200"` 说话人对齐与空隙补全） | 原生支持（强） | 长会议、多人访谈、中文高精度 |
| **小米 MiMo** (`mimo-v2.5-asr`) | `MimoAsrProvider` | **不走 `/audio/transcriptions`（会 404）**，必须走 `POST /chat/completions` 且 `messages[0].content` **只能包含单个 `input_audio` 块，严禁夹带 `text` 块**（否则网关报 400）；同时传 `Authorization: Bearer` 与 `api-key`；支持官方 (`api.xiaomimimo.com/v1`) 与 CN 套餐 (`token-plan-cn.xiaomimimo.com/v1`)；按句号切分并按字数比例分配可点击时间戳 | 暂不支持 | 日常口述、单人笔记、极速出字（~1s）、同 Key 搭配 MiMo 大模型 |
| **OpenAI 兼容** | `OpenAiAsrProvider` | 标准 multipart `POST /audio/transcriptions`；按 `diarized_json → verbose_json → json` 自动降级解析 | 取决于模型（如 `gpt-4o-transcribe-diarize`） | Whisper / `gpt-4o-transcribe` / 自建或第三方中转站 |

### 2.2 如何拓展新 ASR 引擎（3 步）

1. 在 `mobile/lib/data/services/asr/` 下新增类实现 `AsrProvider`；
2. 在 `app_settings.dart` 的 `AsrProviderType` 与 `settings_service.dart` 增加配置持久化字段；
3. 在 `app_controller.dart` 的 `activeAsrProvider`、`api_connectivity_service.dart` 和 `settings_screen.dart` 注册入口即可，其余录音/播控/导出/AI 纪要链路零改动。

---

## 3. AI 纪要与前缀缓存（Context / Prefix Caching）优化

用户录完一场 30~60 分钟的会议后，经常会针对**同一份几千字的转写原文**反复切换模板（`会议纪要` → `核心摘要` → `访谈观点` → `口语润色`），或者补充重点打点后重新生成摘要。

### 3.1 消息边界缓存架构（实测踩坑总结）

`LlmSummaryService`（`mobile/lib/data/services/llm/llm_summary_service.dart`）采用严格的前缀不变结构：

```text
Message 0 (role: "system")   <-- 绝对不变的缓存前缀（与模板、打点无关）
  ├── 固定系统指令（角色、忠实原文、输出 Markdown 与 [MM:SS] 时间戳约束）
  └── 完整带时间戳与说话人的转写原文

Message 1 (role: "user")     <-- 极短的动态后缀
  ├── 用户标记的重点打点列表（可随时增删改，不破坏上文缓存）
  └── 本次选中的模板名称与整理要求
```

**关键工程实测结论**：
- **为什么不能把原文和模板拼在同一条 `user` 消息里？** 实测发现，DeepSeek 支持单消息内按 token 块前缀匹配，但 **小米 MiMo 的隐式前缀缓存按消息边界生效**——把原文与动态模板拼在同一条 `user` 消息内时，MiMo 返回 `cached_tokens = 0`；将静态转写原文移入 `system` 消息后，第二次切换模板立刻命中 **`1856 / 1912 tokens`（97.1% 命中）**，长文实测高达 **`2496 / 2512 tokens`（99.4% 命中）**。
- **跨厂商统一兼容**：`system` 放静态原文 + `user` 放动态任务这套标准结构，对 **小米 MiMo（`mimo-v2.6-flash` / `mimo-v2.6-pro`）**、**DeepSeek（`deepseek-chat`）** 与 **OpenAI** 三家前缀缓存同时生效，且无需传非标参数。
- **统一命中统计**：同时解析 DeepSeek 的 `usage.prompt_cache_hit_tokens` 与 MiMo/OpenAI 的 `usage.prompt_tokens_details.cached_tokens`，命中时在详情页 Toast 直接反馈 `· 命中缓存 N tokens`。
- **UTF-8 解码加固**：所有 JSON 响应统一通过 `utf8.decode(resp.bodyBytes, allowMalformed: true)` 解析，彻底避免国内网关或反代未返回 `charset=utf-8` 响应头时的中文乱码问题。

---

## 4. 本机离线模型技术选型笔记（Phase 2 预研）

面向后续 `localModel` 离线模式，已对比主流中文端侧 ASR 方案：

| 候选模型 | 量化体积 | 内存峰值 | 推理速度（骁龙 8 Gen 2） | 中文/方言 | 原生说话人区分 | 结论 |
| --- | --- | --- | --- | --- | --- | --- |
| **SenseVoice-Small (int8)** | ~230 MB | ~550–600 MB | 极快（非自回归，RTF 极低） | 优秀（中英粤日韩） | 无 | **Phase 2 首选默认离线模型** |
| **FireRedASR2-AED (int8)** | ~500–740 MB | 较高 | 较慢于 SenseVoice | 极强（方言/噪声） | 无 | 可选高精度增强包（8B LLM 版仅适合服务端） |
| **Whisper Small (int8)** | ~240 MB | ~500 MB | 中等 | 良好（多语种强） | 无 | 多语种备选 |

实施原则：端侧模型必须走**应用内按需下载**（绝不打进基础 APK，保证基础安装包始终维持在 ~20 MB 级别），通过 `sherpa-onnx` / ONNX Runtime 独立封装为本地 `AsrProvider` 插件。
