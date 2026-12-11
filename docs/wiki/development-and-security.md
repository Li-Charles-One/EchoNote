# 开发、构建与安全红线

## 1. 本地开发环境要求

| 工具 | 推荐版本 | 用途 |
| --- | --- | --- |
| Flutter / Dart | Flutter 3.24+（实测 3.50.1 / Dart 3.14） | 跨平台应用框架 |
| OpenJDK | 17 或 21 | Android Gradle 构建 |
| Android SDK | Platform 37 / Build-Tools 36.1+ / `minSdk 24` | Android 编译与模拟器（`permission_handler 13.x` 要求 `compileSdk = 37`） |
| Xcode + CocoaPods | Xcode 16+ / CocoaPods 1.15+（macOS） | iOS 编译与真机签名 |

### macOS Android 模拟器调试小贴士

如果本机开启了代理工具导致模拟器内 DNS 解析失败（`ECONNREFUSED`），启动模拟器时显式指定公共 DNS：

```bash
"$ANDROID_HOME/emulator/emulator" -avd EchoNote_Phone \
  -gpu host -no-boot-anim -dns-server 223.5.5.5,119.29.29.29
```

---

## 2. 日常质量检查与测试

每次提交或打包前必须运行：

```bash
cd mobile
flutter pub get
flutter analyze --no-fatal-infos
flutter test -r expanded
```

当前离线单元测试覆盖（`mobile/test/widget_test.dart`）：
- `WavMerger` 多段 16kHz PCM WAV 无损合并与时长估算
- `ExportService` Markdown（含自定义说话人/摘要/打点）与 SRT 字幕格式生成
- Obsidian Island 胶囊按钮与电平刻度组件渲染交互
- `MimoAsrProvider` 纯 `input_audio` 报文协议、请求头及按句比例时间戳切分（含缺失 `charset=utf-8` 响应头容错）
- `LlmSummaryService` `system` 静态前缀一致性与 `cached_tokens` 命中解析

---

## 3. 正式包构建命令

### Android（推荐纯 `arm64-v8a` 轻量包，~19.6 MB）

```bash
cd mobile
flutter build apk --release --target-platform android-arm64
# 输出：mobile/build/app/outputs/flutter-apk/app-release.apk
```

### iOS

```bash
# macOS 首次需确保指向完整 Xcode（而非仅 CommandLineTools）：
# sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
# sudo xcodebuild -runFirstLaunch

cd mobile
flutter pub get
cd ios && pod install && cd ..
flutter build ios --release
```

---

## 4. 安全与零密钥发布红线（不可违背）

1. **严禁向任何安装包注入密钥**：构建命令绝对不允许通过 `--dart-define`、硬编码常量或资源文件打包任何 API Key（豆包 / MiMo / DeepSeek / OpenAI）。`SettingsService` 不保留任何编译期密钥默认值。
2. **发版前必做 APK 全量二进制审计**：使用内存 `zipfile` 扫描（不要在 macOS 大小写不敏感 APFS 上直接 `unzip`，R8 混淆资源名会冲突）校验所有条目均不含任何本机密钥片段。
3. **提交前必做 Git 暂存区审计**：`git diff --cached` 不得出现任何真实 Key、私人主机 IP、私有令牌或本地环境文件（`.env`、`.agent-memory/` 已纳入 `.gitignore`）。
4. **API Key 设备本地隔离**：所有密钥仅由用户在 App「设置」页自行填写，加密写入 Android Keystore / iOS Keychain。
5. **合规部署边界**：国内未备案主机仅用于合规私有网络（如 Tailscale 中继），禁止在其上开放未备案的公网同步站点。
