<div align="center">
  <img width="128" height="128" src="docs/xmair_readme_icon.png" alt="XMAir">
  <h1>XMAir</h1>
  <p>基于 XMPlus 深度魔改重构的极简液态玻璃音频客户端（ximalaya 第三方客户端）</p>

  ![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?logo=flutter&logoColor=white)
  ![Dart](https://img.shields.io/badge/Dart-3.14+-0175C2?logo=dart&logoColor=white)
  ![Android](https://img.shields.io/badge/Android-ARM64%20%7C%20120Hz-3DDC84?logo=android&logoColor=white)
  ![Liquid Glass](https://img.shields.io/badge/Shader-Liquid%20Glass%20GLSL-4F93F7)
  ![MediaKit](https://img.shields.io/badge/Audio-media__kit%20%2B%20audio__service-5E35B1)
  [![GitHub release](https://img.shields.io/github/v/release/JaffryGao/XMAir)](https://github.com/JaffryGao/XMAir/releases/latest)
  [![License](https://img.shields.io/badge/license-AGPL--3.0--or--later-blue)](LICENSE)
</div>

<br/>

> [!IMPORTANT]
> 1. **传播限制**：请不要在国内社交媒体（包括但不限于 Bilibili、小红书、贴吧）传播本应用；将本应用分享给他人时应当主动告知此事。
> 2. **版权与会员声明**：本项目基于 [XMPlus](https://github.com/teikengstudio/XMPlus) 二次开发，**不提供任何未经授权的 VIP 资源**；如需收听 ximalaya 平台 VIP 资源，请自行前往官方渠道购买会员并登录个人账号。

## 界面预览

### 手机端

| 发现首页 | 沉浸式专辑详情 | 播放详情 |
| :---: | :---: | :---: |
| <img src="docs/screenshots/phone_home.png" width="260" alt="手机端发现首页"> | <img src="docs/screenshots/phone_album.png" width="260" alt="手机端沉浸式专辑详情"> | <img src="docs/screenshots/phone_player.png" width="260" alt="手机端播放详情"> |

### 平板端

| 平板横屏（发现与紧凑液态底栏） | 平板竖屏（双栏设置与外观） |
| :---: | :---: |
| <img src="docs/screenshots/tablet_landscape.png" width="500" alt="平板横屏首页"> | <img src="docs/screenshots/tablet_portrait.png" width="260" alt="平板竖屏设置页"> |

## 核心特性

- **光学液态玻璃悬浮 Dock**：移植 `FlClash / prism_ui` 后台抓帧纹理与超椭圆 GLSL 着色器，支持切页边缘折射水珠、震动反馈与中央圆形封面入口，内部列表卡片保持高对比度无玻璃干扰。
- **专辑封面氛围取色**：根据当前播放专辑封面融合计算主题色彩，并与浅色 / 深色 / OLED 纯黑模式无缝联动。
- **沉浸式播放与系统媒体控制**：支持磁力刻度进度条、下拉收起回到胶囊中心、Android 系统通知栏/控制中心大封面与播放控制。
- **高刷与高效排版**：原生解锁 Android 最高刷新率（120Hz），首页与全部专辑页支持随滑动自动收起顶栏，精简下载与设置项。

## 下载与构建

前往 [Releases](https://github.com/JaffryGao/XMAir/releases) 下载对应安装包。

```sh
flutter pub get --enforce-lockfile
bash tool/build_android_media.sh
flutter build apk --release --split-per-abi --no-pub
```

## 更新日志

完整记录见 [CHANGELOG.md](CHANGELOG.md)。

### v1.0.8
- 新增多端无缝自动同步：冷启动、切回前台与专辑续播自动比对云端最新集数与断点，支持静默追平与一键撤销。
- 新增有声书黑胶沉浸模式：支持旋转唱盘、搓盘微震动、唱针联动进度、文稿/书签浏览及平板横屏常亮摆件模式。
- 全面升级 Android 2×2 / 4×2 / 4×4 拟物动画桌面小组件：支持动态旋转唱盘、唱针抬落、倍速时间校准及冷态唤醒播控。

### v1.0.7
- 修复手机端播放详情页封面消失问题并新增呼吸缩放动效，同时落地播放进度流隔离、图片磁盘缓存与按需解码、液态玻璃降载与存储序列化提速。
- 重构全幅封面沉浸式专辑详情页（折叠吸顶防遮挡、首帧直出、高清原图与状态栏自适应），全面重做设置页、评价页、批量下载页、播放列表与主框架页面。
- 全面优化平板横竖屏体验：底部紧凑居中液态玻璃导航胶囊、修复平板横屏播放页下滑收起手势、统一双栏 24px 圆角卡片布局，同步升级 Flutter 至 `3.50.1`。

### v1.0.6
- 优化“下载任务”与“已下载”页面的操作按钮与搜索栏样式，统一为一致的胶囊操作工具栏。
- 修复 Android 主页面左滑/返回手势错误触发退出流程的问题，改为直接退至后台保持播放与下载存活。

### v1.0.5
- 全面重做全应用所有弹窗与弹出面板，采用干净的高对比度圆角容器、顶部徽标与等宽胶囊操作按钮。
- 重排短信/Cookie 登录、版本更新、跳过建议、下载确认、调整处理、书签备注等全部弹窗内部排版。
- 修复关于页版本号显示内部构建后缀的问题，并移除发布工作流中冗余的 Windows 端构建。

### v1.0.4
- 全面重排平板横屏界面：移除 Android 平板横屏冗余顶栏、优化左侧液态玻璃悬浮胶囊与设置双栏结构，“听过”页支持双列自适应卡片，并修复发现页排行榜卡片底部轻微溢出。
- 修复从其他页面切回“听过 -> 历史”时不刷新最新播放记录的问题，实时合并本地播放进度与云端历史。
- 精简播放设置与下载设置页面，隐藏并发数、重试上限、文件名格式、同名处理、自动下一集、播放顺序与禁用恢复等低频项（最低剩余空间统一调整为 128 MiB）。
- 默认关闭日常非致命错误的模态“运行出错”弹窗提示，避免打断正常收听体验。

### v1.0.3
- 修复使用代理或共享出口 IP 时因 GitHub API 60 次/小时限流（403）导致关于页检查更新失败的问题，新增 GitHub 网页发布页无限制自动兜底。

### v1.0.2
- 规范 Release APK 命名（`-android-arm64-v8a` / `-android-armeabi-v7a` / `-android-x86_64` / `-android-universal`），支持关于页检查更新直接应用内下载并调起安装。
- 同时提供 32 位老设备兼容版与全架构通用版安装包。

### v1.0.1
- 优化 Android 安装包体积：移除冗余捆绑中文字体资产，采用单架构 `--split-per-abi` Release 构建与符号剥离。
- 更新 README 应用图标为透明底立体圆角版本，并同步依赖锁定文件与 GitHub Actions CI 验证流程。

### v1.0.0
- 基于 XMPlus 独立重构为 **XMAir 1.0.0**，采用全新猫耳耳机图标与晴空蓝默认主题。
- 移植 `FlClash / prism_ui` 后台抓帧液态玻璃引擎与超椭圆 GLSL 着色器，新增专辑封面全局氛围取色、磁力刻度进度条与 120Hz 高刷新率支持。

## 许可与致谢

本项目按 [AGPL-3.0-or-later](LICENSE) 开源许可发布；本项目与 ximalaya 无任何隶属、合作或背书关系，请遵守平台规则与当地法律法规。

- [XMPlus](https://github.com/teikengstudio/XMPlus)：原始项目底座（AGPL-3.0）
- [FlClash / prism_ui](https://github.com/chen08209/prism_ui)：后台抓帧液态玻璃引擎与 GLSL 着色器参考（GPL-3.0）
- [PiliPlus](https://github.com/bggRGjQaUbCoE/PiliPlus)：界面结构与桌面端实现参考（GPL-3.0）
