---
schema_version: 1
name: EchoNote — Obsidian Island Minimalism
mode: recommendation
design_read: 面向个人高频录音与长音频复盘场景的跨平台录音转写 App（Flutter 移动端，首要实机为魅族 20 居中挖孔直屏并兼容 iOS；配套轻量电脑 Web 端）。采用「浅色极简舞台 + 纯黑实况胶囊（Obsidian Island）」美学：阅读与列表区保持纯粹浅灰白高呼吸感，录音与播控等实时核心交互收束进纯黑超大圆角胶囊，以暗色同色系圆钮、精密刻度标尺与高对比等宽时间码确立秩序与焦点。
scope:
  page_kind: mobile-app-and-web-companion
  audience: 个人日常长时间录音、会议/访谈转写与复盘用户（中文为主，中英混排）
  themes: [light]
dial_values:
  DESIGN_VARIANCE: 4
  MOTION_INTENSITY: 4
  VISUAL_DENSITY: 4
layout:
  rhythm: 浏览筛选 → 一键起录（黑胶囊） → 专注录音与打点（展开黑岛） → 摘要速览与逐句点听（底部黑播控胶囊）
  regions:
    - 顶部状态与极简导航区（适配魅族 20 居中挖孔安全区）
    - 搜索与单色筛选胶囊区
    - 分组纯白大圆角卡片列表与阅读区
    - 纯黑实况胶囊控制岛（展开录音控制台 / 底部悬浮起录与播控胶囊）
  rationale: 浅色卡片区承担低疲劳的检索、列表扫描与长文稿阅读；纯黑实况胶囊将实时录音计时、电平刻度、打点与播控从内容流中清晰剥离，形成一眼锁定的交互焦点与协调留白。
tokens:
  colors:
    light:
      background: "#F1F2F4"
      surface: "#FFFFFF"
      surface-subtle: "#F6F7F9"
      text: "#141517"
      text-muted: "#7A7E86"
      text-subtle: "#9EA3AC"
      accent: "#FF3B30"
      accent-amber: "#FF9F0A"
      border: "#E6E8EC"
      focus: "#141517"
      island-surface: "#000000"
      island-text: "#FFFFFF"
      island-text-muted: "#9A9AA0"
      island-divider: "#262628"
      island-btn-neutral-bg: "#2C2C2E"
      island-btn-neutral-fg: "#FFFFFF"
      island-btn-stop-bg: "#3B1211"
      island-btn-stop-fg: "#FF3B30"
      island-btn-bookmark-bg: "#422C12"
      island-btn-bookmark-fg: "#FF9F0A"
      status-recording: "#FF3B30"
      status-bookmark: "#FF9F0A"
      status-synced: "#34C759"
      status-error: "#D92D20"
  typography:
    font-body: "PingFang SC, HarmonyOS Sans SC, MiSans, -apple-system, BlinkMacSystemFont, SF Pro Text, Noto Sans CJK SC, sans-serif"
    font-heading: "PingFang SC, HarmonyOS Sans SC, MiSans, -apple-system, SF Pro Display, Noto Sans CJK SC, sans-serif"
    font-tabular: "SF Pro Display, Roboto Mono, JetBrains Mono, ui-monospace, monospace"
    size-body: "15px"
    size-heading: "28px"
    size-card-title: "16px"
    size-timer: "42px"
    size-caption: "12px"
    line-height-body: 1.65
    line-height-heading: 1.2
  spacing:
    xs: "4px"
    small: "8px"
    medium: "16px"
    large: "24px"
    xl: "32px"
    screen-gutter: "16px"
    card-padding: "16px"
    radius-card: "22px"
    radius-island: "32px"
    radius-pill: "9999px"
components:
  island-record-launcher:
    interactive: true
    states: [default, pressed, focus-visible, disabled]
  island-recording-console:
    interactive: true
    states: [default, recording, paused, interrupted, focus-visible]
  island-mini-player:
    interactive: true
    states: [default, playing, paused, scrubbing, focus-visible]
  island-tinted-circle-button:
    interactive: true
    states: [default, pressed, focus-visible, disabled]
  recording-card:
    interactive: true
    states: [default, pressed, syncing, transcribing, error, focus-visible]
  filter-chip-bar:
    interactive: true
    states: [default, selected, focus-visible]
  segmented-view-switch:
    interactive: true
    states: [default, selected, focus-visible]
  transcript-utterance-block:
    interactive: true
    states: [default, active-playing, past-dimmed, focus-visible]
  bookmark-list-card:
    interactive: true
    states: [default, empty, focus-visible]
  ai-summary-card:
    interactive: true
    states: [default, expanded, collapsed, loading, error, focus-visible]
evidence:
  - id: user-ref-rec-pill
    kind: Observed
    method: screenshot
    source: 用户上传参考图 1 (uploaded_media_0_1796996383668.png)
    locator: 浅灰背景上悬浮纯黑大圆角录音胶囊，内含红点与白字时间码、对称竖向微刻度标尺与红中心线、深灰暂停圆钮与暗红停止圆钮
    claim: 确立「浅色底 + 纯黑胶囊」的视觉对比结构、精密微刻度标尺语言及暗色同色系圆钮范式。
  - id: user-ref-live-card
    kind: Observed
    method: screenshot
    source: 用户上传参考图 2 (uploaded_media_1_1796996383668.png)
    locator: 紧凑胶囊到超大圆角纯黑展开卡片的层级结构，含顶部微标题、白字大等宽倒计时、1px 暗灰分隔线及底部暗琥珀暂停/深灰关闭圆钮
    claim: 确立展开黑岛的内部三分构图（标题区 / 时间与状态主区 / 1px 分割线 + 底部圆钮操作区）与克制留白比例。
  - id: approved-nano3-screens
    kind: Observed
    method: screenshot
    source: 经用户确认的 3 张 Nano 3 魅族 20 概念稿 (design-refs/island-nano3-1-library.jpg, island-nano3-2-recording.jpg, island-nano3-3-transcript.jpg)
    locator: 全屏 9:16 魅族 20 居中挖孔布局中的首页、黑岛录音控制台与黑胶囊播控详情页
    claim: 用户明确认可该套三屏整体风格、比例与协调度，作为 Flutter 与 Web 开发的视觉基准。
  - id: brief-meizu20-and-requirements
    kind: Recommended
    source: 用户需求对话（魅族 20 首要实机、Flutter 跨端、长时间后台录音、豆包 2.0/OpenAI 转写、说话人区分、AI 摘要、电脑同步）
    claim: 语义色板、中文优先字体回退栈、8px 间距标尺、无障碍对比目标与动效规范均为针对该产品场景推导的可实施推荐值。
unknowns:
  - subject: 深色模式（Dark Theme）是否需要
    reason: 当前阶段仅确认了浅色舞台 + 纯黑胶囊视觉方向，尚未单独确认是否需要全暗夜模式；默认聚焦 single light theme，后续按需增量扩展。
  - subject: 电脑端 Web 控制台的实机大屏断点细节
    reason: 本轮参考图聚焦手机竖屏；桌面端断点与双栏比例将在 Phase 3 实现 Web 端时结合本规范 tokens 补全并实测。
exceptions:
  - rule: 单一浅色主题中的纯黑高对比区块
    reason: 用户提供的核心参考图明确采用「浅灰白页面 + 纯黑 #000000 实况胶囊」的强对比岛式美学，因此保留独立语义 `island-*` tokens，而非强制将所有表面统一为浅色。
---

## Design Read

> Reading this as: 跨平台长时间录音与 AI 转写 App（Flutter 移动端，魅族 20 居中挖孔直屏为首要实机并兼容 iOS；配套轻量电脑端 Web 控制台）for 个人高频会议、访谈与灵感记录用户, with 「浅色极简舞台 + 纯黑实况胶囊（Obsidian Island）」视觉方向, preserving 极致协调的留白比例、中英文与等宽时间码高可读性、长录音防丢状态清晰可见与零冗余装饰。

### 核心气质与取舍
- **外轻内深（Light Stage, Obsidian Island）**：85% 的阅读与管理空间保持在冷静的浅灰白（`#F1F2F4` 底 + `#FFFFFF` 大圆角卡片），保证连续阅读上万字转写稿不疲惫；所有实时交互焦点（起录胶囊、展开录音控制台、底部音频播控岛）全部收进纯黑 `#000000` 超大圆角容器，一眼锁定操作重心。
- **硬件级精密克制**：借鉴用户参考图中的对称微刻度标尺、1px 暗灰分隔线和暗色同色系圆钮（暗红配朱红停止、暗琥珀配亮橙打点/暂停、深炭灰配纯白辅助操作），摒弃浮夸渐变、霓虹光晕与无意义卡片描边。
- **平台尊重**：手机端针对**魅族 20 居中极小挖孔直屏**预留干净的顶部状态栏安全区，不强行伪造 iPhone 黑色药丸挖孔；在 iOS 设备上则自然适配灵动岛安全区，并可将纯黑胶囊语言直接延伸到 iOS Live Activities。

### Dials 设定理由（Recommended）
- **DESIGN_VARIANCE = 4**：页面骨架高度一致、克制可预测（列表、录音、详情遵循统一卡片与底部胶囊规律），仅通过「浅色阅读区 vs 纯黑实况岛」的鲜明材质反差制造高级辨识度。
- **MOTION_INTENSITY = 4**：克制但有质感。动效只服务于物理连续性——底部起录胶囊丝滑展开为录音控制台、实时刻度与播放进度跟手响应、正在播放的文稿块柔和切换，不做干扰专注的装饰性弹跳。
- **VISUAL_DENSITY = 4**：中高呼吸感。每个屏幕控制在 1 个核心焦点与清晰的信息层级，确保单手在魅族 20 上盲操打点、暂停、点字回放时零误触。

---

## Colors

所有颜色均归入 `light` 主题的语义 Token（`Recommended` 实现值，色彩气质源自 `Observed` 参考图）。严禁在业务组件中写死散落色值。

### 浅色舞台（阅读与列表区）
| 语义 Token | 色值 | 用途与边界 |
| --- | --- | --- |
| `background` | `#F1F2F4` | 页面主画布底色，衬托纯白卡片与纯黑实况岛 |
| `surface` | `#FFFFFF` | 录音卡片、AI 摘要卡、重点打点卡、当前播放高亮句卡 |
| `surface-subtle` | `#F6F7F9` | 搜索输入框、未选中分段槽位、轻量状态提示胶囊 |
| `text` | `#141517` | 标题、正文、当前播放转写段落主文字 |
| `text-muted` | `#7A7E86` | 时间、说话人标签、已读/未读弱化段落、元数据 |
| `text-subtle` | `#9EA3AC` | 占位提示文字、次级图标 |
| `border` | `#E6E8EC` | 极细内部分割线（卡片内部行间 hairline），卡片外框原则上不加描边 |
| `focus` | `#141517` | 键盘/焦点环（Web 端及无障碍焦点 2px 外环） |

### 纯黑实况胶囊（实时录音与播控岛）
| 语义 Token | 色值 | 用途与边界 |
| --- | --- | --- |
| `island-surface` | `#000000` | 起录胶囊、展开录音控制台、底部音频播控胶囊底色 |
| `island-text` | `#FFFFFF` | 胶囊内主时间码、主文案、主图标 |
| `island-text-muted` | `#9A9AA0` | 胶囊内录音标题、剩余时间、次级刻度与状态说明 |
| `island-divider` | `#262628` | 胶囊内唯一 1px 水平分隔线 |
| `island-btn-neutral-bg` / `fg` | `#2C2C2E` / `#FFFFFF` | 暂停（录音中）、倍速胶囊（`1.5×`）等中性操作 |
| `island-btn-stop-bg` / `fg` | `#3B1211` / `#FF3B30` | 录音启动红点外环、录音停止圆钮（高警觉破坏性/主动作） |
| `island-btn-bookmark-bg` / `fg` | `#422C12` / `#FF9F0A` | 录音中一键打点圆钮、播控暂停强调圆钮、进度条打点圆点 |

### 功能状态色（与品牌强调区分）
- `status-recording` (`#FF3B30`)：仅用于正在录音指示点、实时游标线、停止键核心，不得滥用于普通按钮。
- `status-bookmark` (`#FF9F0A`)：仅用于打点书签标记与打点圆钮。
- `status-synced` (`#34C759`)：已同步成功微状态提示（配合云朵勾选图标，不靠纯色表达）。
- `status-error` (`#D92D20`)：转写失败/上传异常提示（配合错误文案与重试入口）。

### 对比度目标（Recommended，待 UI 实装后实测验证）
- 浅色正文 `text` on `surface`（`#141517` / `#FFFFFF`）：目标 ≥ 15:1（满足 WCAG AAA）。
- 浅色次要文字 `text-muted` on `surface`（`#7A7E86` / `#FFFFFF`）：目标 ≥ 4.0–4.5:1（大字与辅助元信息；小号核心可读文案在实现验收时按 ≥ 4.5:1 校核，必要时微调至 `#686C74`）。
- 黑岛白字 `island-text` on `island-surface`（`#FFFFFF` / `#000000`）：21:1。
- 黑岛暗色圆钮图标（`#FF3B30` on `#3B1211`、`#FF9F0A` on `#422C12`、`#FFFFFF` on `#2C2C2E`）：图标均使用高明度纯色且附文字或明确形状语义，实现后在魅族 20 真机低亮度下实测可读性。

---

## Typography

### 字体栈与版权/覆盖策略（Recommended）
- **移动端优先跟随系统原生中文无衬线字体**：Android（魅族 Flyme）走 `HarmonyOS Sans SC / MiSans / Noto Sans CJK SC / Roboto` 系统默认无衬线，iOS 走 `PingFang SC / SF Pro`，零额外大体积中文字体包下载负担，保证原生锐利渲染与完整汉字覆盖。
- **数字与时间码强制启用等宽数字特性（`fontFeatureSettings: [FontFeature.tabularFigures()]` / `font-variant-numeric: tabular-nums`）**：避免长时间录音 `01:24:36` 每秒跳动产生横向抖动。

### 字阶规范
| 角色 | Token / 数值 | 字重 | 行高 | 说明 |
| --- | --- | --- | --- | --- |
| 页面大标题 | `size-heading` (`28px`) | Semibold (600) | `1.2` | 首页「录音」大标题，字距略收（`-0.02em`） |
| 导航栏标题 | `17px` | Semibold (600) | `1.3` | 详情页与录音页顶栏标题，单行省略 |
| 录音计时器 | `size-timer` (`42px`) | Medium (500) | `1.1` | 黑岛内纯白等宽数字，视觉重心 |
| 卡片标题 | `size-card-title` (`16px`) | Semibold (600) | `1.35` | 录音名称、摘要卡标题、打点卡标题 |
| 转写正文 | `size-body` (`15px`) | Regular (400) | `1.65` | 长文稿舒适阅读行高，段间距 `16px` |
| 元信息 / 胶囊标签 | `size-caption` (`12px–13px`) | Medium (500) | `1.4` | 说话人 + 时间戳、分段保护提示、打点时间 |

---

## Spacing and Shape

基于 **4px 微步进 / 8px 主标尺**，以大圆角与克制留白构建秩序感：
- **基础间距**：`xs: 4px`、`small: 8px`、`medium: 16px`、`large: 24px`、`xl: 32px`。
- **页面边距**：手机端统一 `screen-gutter: 16px`；卡片内部 `card-padding: 16px`（详情页 AI 摘要卡与录音岛内边距 `20px`）。
- **圆角层次（同心圆角原则）**：
  - 实况黑岛容器：`radius-island: 32px`（展开录音大卡 `32px–36px`，底部悬浮起录/播控胶囊 `32px` 或 `9999px` 全胶囊）；
  - 浅色内容卡片：`radius-card: 22px`（列表卡、AI 摘要卡、重点打点卡、当前高亮文稿卡）；
  - 筛选胶囊 / 分段控件 / 倍速按钮：`radius-pill: 9999px`；
  - 黑岛内部圆钮：直径 `52px–56px` 正圆，满足单手盲操热区（≥ `48dp`）。
- **阴影与层级**：浅色卡片依赖 `#FFFFFF` 与 `#F1F2F4` 的明度差分层，不加厚重投影；仅底部悬浮黑胶囊使用极克制的柔和底部浮影（`0 10px 28px rgba(0,0,0,0.14)`）表达悬浮层级。

---

## Layout

### 命名节奏（Named Rhythm）
`浏览筛选 → 一键起录（黑胶囊） → 专注录音与打点（展开黑岛） → 摘要速览与逐句点听（底部黑播控胶囊）`

### 3 个核心手机屏区域秩序（魅族 20 基准，兼容 iOS）
1. **录音库首页（Library）**
   - 顶部安全区（避让魅族 20 居中挖孔，不绘制伪灵动岛）→ 标题行（左 `录音`，右「同步状态」「设置」两枚纯白圆钮）→ 搜索框 → 横向单色筛选胶囊（`全部` 黑底白字激活，`已转写 / 有打点 / 已同步`）→ 按日期分组（`今天 / 本周`）的纯白卡片列表（底部留足 `96px` 安全滚动余量）→ 悬浮在手势条上方 `12px` 的**纯黑起录胶囊**（左「开始录音 + 微刻度波纹」，右暗红晕环红点按钮）。
2. **长时间录音控制台（Recording Console）**
   - 顶栏（左返回、中 `自动分段保护 · N段` 静默状态胶囊、右菜单）→ 上半屏核心**纯黑展开实况岛**（上：录音标题；中：红点 + `01:24:36` 等宽计时 + 右侧对称微刻度实时电平尺；`1px` 暗灰分隔线；下：深炭灰「暂停」、暗琥珀「打点」、暗红「停止」三枚正圆按钮 + 右侧简洁音频参数/语音模式提示）→ 下半屏纯白**重点打点卡**（倒序展示最新打点，点击可立即补充一句短标签）。
3. **转写与 AI 纪要详情页（Transcript & Summary）**
   - 精简顶栏（左返回、中标题、右仅保留「分享导出」「更多」两图标，避免拥挤）→ 三段式胶囊切换（`文稿 / AI 纪要 / 打点 N`）→ 顶部可折叠纯白 `AI 摘要` 卡 → 宽裕留白的说话人分段文稿流（底部留足 `132px` 滚动缓冲，绝不与播控岛重叠）→ 底部悬浮**纯黑播控胶囊**（上：微刻度进度条 + 红游标 + 橙打点圆点 + 左右等宽时间；`1px` 暗灰线；下：左 `1.5×` 胶囊，中 `↺15 / 暗琥珀暂停圆钮 / 15↻`，右音频输出/说话人快捷入口）。

### 电脑端 Web 控制台延展（Recommended，Phase 3 实测微调）
- 复用同一套语义 Tokens：左侧固定 `280px` 浅色录音库侧栏，右侧双栏呈现（左宽栏：带时间戳与说话人的转写阅读区；右辅栏 `340px`：AI 纪要与重点打点列表），顶部或底部居中悬浮同款**纯黑播控胶囊**，保持跨端一眼同源。

---

## Components

| 组件 | 核心职责 | 必须实现状态 | 关键视觉与交互规则 |
| --- | --- | --- | --- |
| `island-record-launcher` | 首页底部一键起录黑胶囊 | `default`, `pressed`, `focus-visible`, `disabled` | 高度 `64px`，`island-surface` 底色；按下轻微缩放 `0.98` 并衔接到录音黑岛展开过渡 |
| `island-recording-console` | 录音页主控黑岛 | `default`, `recording`, `paused`, `interrupted`, `focus-visible` | 录中红点慢呼吸 + 实时微刻度律动；暂停态红点变静止灰、刻度归零；来电中断态顶部提示「已安全保存当前分片，通话结束后可继续」 |
| `island-mini-player` | 详情页底部悬浮播控黑岛 | `default`, `playing`, `paused`, `scrubbing`, `focus-visible` | 支持拖拽微刻度进度条即时预览时间与打点吸附；`1.5×` 点击循环切换 `0.75× / 1.0× / 1.25× / 1.5× / 2.0×` |
| `island-tinted-circle-button` | 黑岛内功能圆钮 | `default`, `pressed`, `focus-visible`, `disabled` | 直径 ≥ `52px`；三种语义变体：`neutral`（暂停）、`bookmark`（暗琥珀打点）、`stop`（暗红停止）；所有圆钮带无障碍语义标签 |
| `recording-card` | 首页单条录音卡 | `default`, `pressed`, `syncing`, `transcribing`, `error`, `focus-visible` | 最多展示 3 层信息（标题 + 时长 / 元数据与状态图标 / 可选 1–2 行 AI 摘要预览）；转写中显示克制行内进度条；失败态提供明确重试提示 |
| `filter-chip-bar` | 首页筛选胶囊条 | `default`, `selected`, `focus-visible` | 选中为 `#141517` 黑底白字，未选中为纯白/浅灰底深字，横向可滚不换行 |
| `segmented-view-switch` | 详情页三段视图切换 | `default`, `selected`, `focus-visible` | 浅灰底槽 + 选中项纯黑实心胶囊平滑滑动切换 `文稿 / AI 纪要 / 打点` |
| `transcript-utterance-block` | 单段说话人转写块 | `default`, `active-playing`, `past-dimmed`, `focus-visible` | 点击整段即时跳转音频；`active-playing` 抬升为纯白圆角卡 + 主墨色文字 + 红点呼吸指示；点击说话人名可弹出全局改名面板 |
| `bookmark-list-card` | 打点列表卡 | `default`, `empty`, `focus-visible` | 每行左侧等宽时间码 + 红/橙圆点 + 备注文字；空态给出简洁一句引导「录音时点击打点即可标记重点时刻」 |
| `ai-summary-card` | 详情页 AI 摘要卡 | `default`, `expanded`, `collapsed`, `loading`, `error`, `focus-visible` | 默认展示前 2–3 条要点并可折叠；加载态使用柔和浅灰骨架行；要点中 `[MM:SS]` 时间戳可点击直跳音频 |

---

## Motion

- **原则**：克制、跟手、带物理惯性，绝不拖慢频繁操作（如连续打点、切句回听）。
- **关键时长与曲线（Recommended）**：
  - 按钮按压缩放（`0.97`）与胶囊切换：`150ms–200ms`，`easeOutCubic`。
  - 首页黑胶囊 → 录音黑岛的 Hero 展开/收起：`280ms–320ms`，柔和弹簧曲线（无过度回弹）。
  - 播放联动滚动与高亮段落切换：`220ms` 淡入平滑居中滚动，避免生硬跳变。
  - 录音实时微刻度尺：跟随音频分贝帧（`30–60fps` 平滑插值，低功耗模式可降采样至 `20fps`）。
- **减弱动态效果（Reduced Motion）**：尊重系统 `MediaQuery.disableAnimations` / `prefers-reduced-motion: reduce`，关闭呼吸灯、缩放与 Hero 形变，改用 `100ms` 瞬时淡入淡出和静态清晰红点。

---

## Accessibility

- **触控热区**：手机端所有可点击控件（黑岛圆钮、筛选胶囊、顶栏图标、倍速按钮、打点项）触控面积不小于 `48 × 48 dp`；相邻危险操作（暂停 vs 停止）保持 ≥ `16dp` 间距，避免长录音误触停止（停止按钮可配置轻按确认或清晰二次反馈）。
- **非纯色状态传达**：录音中、暂停、已同步、转写中、失败均通过「图标 + 文案 + 颜色」双重或三重表达，不依赖红绿单独区分。
- **字体缩放与防遮挡**：所有底部悬浮黑胶囊均通过动态底部 `padding` 预留列表与文稿滚动余量，在系统大字号（`1.3×`）下列表与正文不得被底部胶囊裁切或遮挡。
- **焦点可见性**：Web 端与外接键盘模式下，浅色区提供 `2px solid #141517` 焦点外环，黑岛内部提供 `2px solid #FFFFFF` 清晰焦点外环。

---

## Anti-Patterns

针对本产品明确禁止以下 5 类设计退化：

1. **视觉过载破坏岛式聚焦**：禁止在浅色卡片上叠加彩色渐变背景、厚阴影、多重彩色标签或花哨边框；黑岛之外必须保持极简克制，否则纯黑胶囊的视觉锚点会失效。
2. **伪造 iPhone 灵动岛或侵占挖孔区**：魅族 20 是居中极小圆形挖孔，禁止在顶部强行画一个假的宽黑药丸条；非录音态保持原生干净状态栏，黑岛与挖孔严格遵守系统 `SafeArea`。
3. **长录音无安全反馈或误触停止**：禁止把「已分段保存」藏在深层设置里，也禁止将暂停/打点/停止做成视觉毫无区分的三个同色按钮；必须维持「炭灰暂停 / 暗琥珀打点 / 暗红停止」语义分化。
4. **播控条遮挡最后一段文稿**：禁止把底部悬浮黑胶囊直接叠在无底部留白的滚动区上方，导致用户永远点不到或看不清最后几句话。
5. **非等宽数字抖动与中英混排拥挤**：禁止用比例字体渲染实时计时器（每秒跳动晃眼），也禁止转写正文行高低于 `1.55` 或将超过 3 个图标塞进详情页顶栏。

---

## Sources and Inference

- **Observed（已观察视觉依据）**：
  - 用户上传的 2 张灵动岛 / 实况胶囊参考图（`uploaded_media_0_1796996383668.png`、`uploaded_media_1_1796996383668.png`），直接决定了「浅色底 + 纯黑超大圆角胶囊 + 精密刻度 + 暗色圆钮 + 1px 暗灰线」核心视觉语言。
  - 经用户确认认可的 3 张 Nano 3 魅族 20 概念图（`design-refs/island-nano3-1-library.jpg`、`island-nano3-2-recording.jpg`、`island-nano3-3-transcript.jpg`），确立了三屏的信息架构与比例协调基准。
- **Recommended（推导的工程落地规范）**：
  - 具体 Hex 语义 Token、8px 间距体系、中文字体系统回退栈、无障碍对比度目标、微动效曲线与桌面 Web 端延展布局均根据以上观察结果与 Flutter / Web 工程约束推导而来，须在后续实际 UI 编码与魅族 20 真机测试中逐项验证（尤其核验暗色圆钮与次要灰字在真机屏幕上的实测可读性）。
