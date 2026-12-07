<div align="center">
  <img width="128" height="128" src="assets/branding/xmair_icon.png" alt="XMAir">
  <h1>XMAir</h1>
  <p>基于 XMPlus 深度魔改重构的极简液态玻璃音频客户端（ximalaya 第三方客户端）</p>

  ![Flutter](https://img.shields.io/badge/Flutter-3.47+-02569B?logo=flutter&logoColor=white)
  ![Dart](https://img.shields.io/badge/Dart-3.13+-0175C2?logo=dart&logoColor=white)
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

| 未播放任何音频状态 | 播放蓝色专辑状态（白天模式） | 播放红色专辑状态（深夜模式） |
| :---: | :---: | :---: |
| <img src="docs/screenshots/idle.png" width="260" alt="未播放状态"> | <img src="docs/screenshots/blue_day.png" width="260" alt="蓝色专辑白天模式"> | <img src="docs/screenshots/red_night.png" width="260" alt="红色专辑深夜模式"> |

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

## 许可与致谢

本项目按 [AGPL-3.0-or-later](LICENSE) 开源许可发布；本项目与 ximalaya 无任何隶属、合作或背书关系，请遵守平台规则与当地法律法规。

- [XMPlus](https://github.com/teikengstudio/XMPlus)：原始项目底座（AGPL-3.0）
- [FlClash / prism_ui](https://github.com/chen08209/prism_ui)：后台抓帧液态玻璃引擎与 GLSL 着色器参考（GPL-3.0）
- [PiliPlus](https://github.com/bggRGjQaUbCoE/PiliPlus)：界面结构与桌面端实现参考（GPL-3.0）
