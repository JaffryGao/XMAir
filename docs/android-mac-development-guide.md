# XMAir：Mac 上的 Android 开发与验收指南

本文面向本仓库的 Flutter Android 版本，覆盖 Mac 环境检查、构建、模拟器安装、交互验收和失败定位。命令应从仓库根目录执行。文中的版本号来自当前仓库配置或本机盘点；升级前先确认 CI 与项目配置，不要把示例版本当作自动升级建议。

## 1. 项目当前使用的 Android 工具链

| 项目 | 当前仓库或本机值 |
| --- | --- |
| Flutter | 仓库 CI 固定为 `3.47.9` |
| Android Gradle Plugin | `9.5.1` |
| Gradle Wrapper | `9.9.0` |
| JDK | `17` |
| `compileSdk` / `targetSdk` | `36` / `36` |
| NDK | `28.2.13676358` |
| 本机 Android SDK | `$HOME/Library/Android/sdk` |
| 当前模拟器 | `emulator-5554`，Android 15 / API 35，ARM64，1080×2400 |
| 本机 AVD | `XMAirPhone` |

仓库的 Android CI 已使用 ARM64 Debug 构建参数。当前项目含 ARM64 原生媒体工具，因此本机 ARM64 模拟器优先用 `--target-platform android-arm64` 构建。其他 ABI 是否能构建，须以各 ABI 所需的原生依赖为准。

## 2. 开始前：确认仓库和 Mac 环境

先确认当前目录、已有改动和项目要求，避免误覆盖工作区内容：

```bash
pwd
git status --short
rg -n "flutter-version|distributionUrl|com.android.application|compileSdk|targetSdk|ndkVersion" \
  .github/workflows/android.yml android
```

检查工具版本、Android SDK 路径、模拟器连接和 AVD：

```bash
which flutter
flutter --version
flutter doctor -v
java -version
echo "$ANDROID_HOME"
echo "$ANDROID_SDK_ROOT"
adb version
adb devices -l
emulator -list-avds
```

本项目应使用 CI 指定的 Flutter 版本。当前 Mac 的固定版本路径是：

```bash
/tmp/xmair-flutter-3.47.9/bin/flutter --version
```

如果 shell 默认 `flutter --version` 与 CI 不一致，构建时使用上面的固定路径，避免由较新 Flutter 重生成 `.dart_tool/package_config.json` 后造成 API 或依赖版本不匹配。

确认 Android SDK 组件：

```bash
ls "$ANDROID_HOME/platforms"
ls "$ANDROID_HOME/build-tools"
ls "$ANDROID_HOME/ndk"
ls "$ANDROID_HOME/cmdline-tools"
```

至少要有项目所需的 Android Platform、Build Tools 和 NDK。`cmdline-tools` 通常提供 `sdkmanager`；没有它时可从 Android Studio 的 SDK Manager 安装 **Android SDK Command-line Tools (latest)**。安装组件或接受 Android SDK 许可属于本机环境变更；先检查提示内容，只接受确实需要且用户已同意的许可，不要用脚本静默绕过。

## 3. 依赖与构建

### 3.1 Dart 依赖

检查锁文件和包配置是否属于同一项目状态：

```bash
git status --short -- pubspec.yaml pubspec.lock .dart_tool/package_config.json
```

只有依赖确实未就绪时才运行 `flutter pub get`。它可能改写 `pubspec.lock` 或 `.dart_tool`；执行前后检查差异，不要为了让命令通过而强制升级依赖或随手覆盖锁文件。

如果网络不可用且本机缓存齐全，可尝试：

```bash
/tmp/xmair-flutter-3.47.9/bin/flutter pub get --offline
```

若 `--enforce-lockfile` 因锁文件中存在当前依赖图不再使用的包而失败，先比较 `pubspec.yaml`、锁文件和已有工作区差异，再决定如何处理；不要直接删锁文件或丢弃用户改动。

### 3.2 构建 ARM64 Debug APK

```bash
/tmp/xmair-flutter-3.47.9/bin/flutter build apk \
  --debug \
  --no-pub \
  --target-platform android-arm64
```

成功时检查产物和元数据：

```bash
ls -lh build/app/outputs/flutter-apk/app-debug.apk
cat build/app/outputs/apk/debug/output-metadata.json
```

Debug APK 供开发和验收使用，不代表 Release 包、签名包或商店包已准备好。若构建意外卡住，先看当前 Flutter/Gradle 进程和最新 Gradle daemon 日志，不要同时启动多个相同构建：

```bash
pgrep -alf "flutter build apk|GradleDaemon|assembleDebug"
ls -lt "$HOME/.gradle/daemon/9.9.0"/daemon-*.out.log | head
tail -n 160 "$HOME/.gradle/daemon/9.9.0/daemon-最新日志编号.out.log"
```

### 3.3 代理与下载失败

先检查当前代理端口是否有进程监听：

```bash
env | rg -i 'https?_proxy|all_proxy'
lsof -nP -iTCP:7890 -sTCP:LISTEN
```

Gradle 使用代理时，代理地址和端口必须与本机代理客户端实际监听值一致。Gradle 配置常见位置是 `~/.gradle/gradle.properties`；修改前备份文件，修改后确认配置有效，保留备份以便恢复。不要把含用户名、密码或令牌的代理配置复制进日志或仓库。

错误线索：

- `UnknownHostException`：DNS 或代理主机解析失败。
- `Connection refused`：代理端口没有服务监听，或地址填错。
- `PKIX path building failed`：Java 信任链或中间代理证书问题；先确认请求是否经代理、证书来源和本机日期，不要关闭 TLS 校验。
- `SSLHandshakeException`：对比 Gradle 与 `curl` 的实际网络路径、代理绕过规则和目标仓库；直连成功不代表 Gradle 走的是同一条路径。
- 下载停滞：查看 Gradle 日志中具体 URL、阶段和重试信息；先验证一个依赖请求，再决定是否调整代理路由。

修改 `nonProxyHosts` 前，确认目标域名是否应该直连，以及系统代理是否能访问它。不要盲目把所有仓库域名都加入绕过列表。

## 4. 模拟器安装、启动和日志

确认模拟器在线，并确认其 ABI 和 Android 版本：

```bash
adb devices -l
adb -s emulator-5554 shell getprop ro.build.version.release
adb -s emulator-5554 shell getprop ro.build.version.sdk
adb -s emulator-5554 shell getprop ro.product.cpu.abi
```

安装刚生成的 APK：

```bash
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
```

取得应用包名并解析可启动 Activity：

```bash
aapt dump badging build/app/outputs/flutter-apk/app-debug.apk | rg "package:|launchable-activity:"
adb -s emulator-5554 shell cmd package resolve-activity --brief <应用包名>
```

使用解析出的 Activity 启动应用：

```bash
adb -s emulator-5554 shell am start -n <应用包名>/<Activity完整类名>
```

如果 `aapt` 不在 `PATH`，使用已安装 Build Tools 中的对应版本，例如：

```bash
"$ANDROID_HOME/build-tools/36.0.0/aapt" dump badging \
  build/app/outputs/flutter-apk/app-debug.apk
```

保留重现问题所需日志：

```bash
adb -s emulator-5554 logcat -c
# 复现问题后：
adb -s emulator-5554 logcat -d > /tmp/xmair-logcat.txt
adb -s emulator-5554 logcat -b crash
```

截图用于视觉留档：

```bash
adb -s emulator-5554 exec-out screencap -p > /tmp/xmair-phone.png
```

## 5. 交互验收方法

1. 每个操作前导出当前 UI hierarchy：

   ```bash
   adb -s emulator-5554 exec-out uiautomator dump /dev/tty \
     > /tmp/xmair-ui.xml
   ```

2. 根据 XML 中目标节点的 `bounds="[x1,y1][x2,y2]"` 计算中心点，再执行点击。不要凭截图猜控件坐标。若节点不可见但存在可滚动区域，先滚动并重新导出 hierarchy。

3. 对 Flutter 自绘区域，若无障碍树不暴露预期节点，先记录为可访问性/自动化覆盖限制；结合屏幕尺寸和截图定位做人工检查，不要把截图像素位置说成 UI hierarchy 验证。

4. 对手势要记录起止位置、方向、预期状态和实际状态；检查动画是否完整、是否误触页面返回、是否留下点击穿透或残影。

本版本重点验收：

- 主导航的玻璃胶囊跟随点击平滑切换，快速连续点击时选中态与内容一致。
- 播放页向下滑后收起，播放控制缩到页面底栏胶囊的视觉正中央；播放状态和进度连续。
- 从底栏播放器上滑重新展开，封面、标题、进度、播放按钮与播放队列状态一致。
- “我的收听”默认顺序中，“历史”位于“听更新”之前；手动排序后顺序能保存，切换页面或重启后仍按保存顺序显示。
- 首页、列表、播放页、设置页在窄手机竖屏下没有横向溢出、标题遮挡或底栏覆盖主要内容。
- 多尺寸桌面小组件：检查系统添加小组件列表、实际渲染、点击后的路由和尺寸变化；小组件需在真实 Android Launcher 上检查，模拟器 Launcher 结果要单独记录。

每项记录“操作、预期、实际、结果、截图或日志路径”。构建成功只证明代码能够打包，不代表这些交互已验收。

## 6. OPPO Pad mini 竖屏与横屏

手机模拟器不能证明平板布局适配。至少使用 Android Studio Device Manager 创建一个平板 AVD，优先选择接近目标平板宽高比和像素密度的设备配置，并安装与本机构架匹配的 ARM64 系统映像。

列出并启动 AVD：

```bash
emulator -list-avds
emulator -avd <平板AVD名称>
```

检查设备显示尺寸与密度：

```bash
adb -s <平板序列号> shell wm size
adb -s <平板序列号> shell wm density
```

竖屏检查完成后，从模拟器旋转控制或系统界面切换横屏，确认页面重新排版而非简单拉伸；再检查导航胶囊、播放器、分类栏、网格列数、底部安全区和弹窗位置。横竖屏切换后还要确认当前 tab、滚动位置和播放状态没有意外丢失。

模拟器只能覆盖配置的分辨率、密度、Android 版本和输入方式。最终 OPPO Pad mini 验收需连接实体设备：

```bash
adb devices -l
```

设备上需启用开发者选项和 USB 调试，并在设备端确认授权。记录真实设备型号、Android 版本、屏幕分辨率/密度、横竖屏结果和桌面 Launcher 小组件表现。不得将 AVD 结果表述为 OPPO 真机结果。

## 7. 常见失败的判断顺序

| 现象 | 先查什么 | 处理方向 |
| --- | --- | --- |
| Flutter API 或插件编译错误 | `flutter --version`、CI 固定版本、`.dart_tool/package_config.json` 来源 | 切回仓库固定 Flutter 后检查依赖包配置；不要先升级依赖 |
| `pub get` 与 lockfile 不一致 | `pubspec.yaml`、`pubspec.lock` 的差异和当前分支改动 | 保留现有差异，确认锁文件是否本来就有改动，再处理依赖解析 |
| Gradle 插件/Wrapper 下载失败 | Wrapper 版本、JDK 版本、代理端口、Gradle daemon 日志中的 URL | 先判定 DNS、代理连接、TLS 或仓库响应是哪一层失败 |
| SDK/NDK/CMake 缺少 | 项目声明版本与 `$ANDROID_HOME` 实际目录 | 通过 Android Studio SDK Manager 安装确切版本；不要只凭“最新”替换 |
| SDK license 提示 | 提示的具体 package 和 license 文件 | 阅读提示并遵循授权；不要静默接受或伪造 license 文件 |
| APK 缺失或时间不更新 | 构建进程退出状态、Gradle `BUILD SUCCESSFUL`、APK 时间戳 | 先查最新日志和进程，再决定是否重试 |
| 安装 ABI 不兼容 | APK 的 native ABI 与设备 `ro.product.cpu.abi` | 对齐目标 ABI 构建；检查项目原生依赖是否提供该 ABI |
| 启动即崩溃 | Crash buffer、包名、Manifest、原生插件初始化 | 先取得最小崩溃栈，再定位首个 XMAir 或插件异常 |
| 平板横屏布局异常 | 屏幕尺寸/密度、窗口尺寸类别、方向切换日志 | 在平板 AVD 与真机分别复现，区分布局断点和系统方向策略 |

同一修复方向连续无效时，停下来收集新证据，不重复更改代理、Gradle 或 SDK 设置。

## 8. 验收结论应怎样写

结论至少说明：

- 使用的仓库提交或工作区状态，以及 Flutter、JDK、Gradle、SDK、设备版本。
- 实际执行的构建命令、退出状态、APK 路径和文件大小。
- 哪些交互在何种设备上通过、失败或未测。
- 模拟器与 OPPO Pad mini 真机结论分别列出。
- 未完成项的证据、阻塞点和下一条可执行步骤。

不要把“APK 存在”写成“安装成功”；不要把“启动成功”写成“手势体验通过”；不要把手机 AVD 或平板 AVD 写成 OPPO Pad mini 真机验收。
