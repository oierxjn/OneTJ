# OneTJ 应用图标流水线

本文说明母版规范、生成流程、各平台产物与验证方法。

## 1. 母版契约

唯一母版：`assets/icon/origin.png`。脚本会校验，不满足直接报错，不做隐式修补。

- **正方形**，建议 ≥1024×1024（当前 1254×1254）
- **完全不透明**：alpha 全 255；不能有透明边、圆角、外阴影
- **满幅**：背景铺到画布四边，没有自带边框/底板/留白
- **构图**：关键内容放在中央安全区
  - Android 自适应：66/108 直径圆（61.1%）保证可见；72/108 是圆形遮罩的可见区
  - Web maskable：80% 直径圆
  - iOS/macOS：squircle 内，避开四角（圆角半径约边长的 22.37%）
- **不接受**：透明外圈、自带圆角、自带边框/阴影、非正方形

旧版 `origin.png` 是“透明画布上的徽章”（21% 透明像素 + 纯色内底），会在校验这一步失败。旧图需要时从 git 历史取回：

```bash
git show <旧 commit>:assets/icon/origin.png > /tmp/origin-old.png
```

## 2. 生成

```bash
python scripts/build_app_icons.py
```

依赖 Python 3 + Pillow + numpy：

```bash
python -m pip install pillow numpy
```

脚本开头会 `os.chdir` 到仓库根目录，任意目录执行均可。**不再需要 `flutter_launcher_icons`**：Android 传统 mipmap 也由本脚本生成。`pubspec.yaml` 里的 `flutter_launcher_icons` 配置是遗留，可后续删除。

## 3. 各平台产物

| 平台 | 产物 | 处理 |
| --- | --- | --- |
| iOS / macOS | `AppIcon.appiconset` | 按 `Contents.json` 直接缩放 |
| Web | `favicon` + `Icon-192/512` | 直接缩放 |
| Web maskable | `Icon-maskable-192/512` | 内容缩到 0.80，四周边缘 clamp |
| Windows | `logo.ico` + `windows/runner/resources/logo.ico` | 直接缩放，多尺寸 ico |
| Android 传统 | `mipmap-*/launcher_icon.png`（48–192） | 直接缩放 |
| Android 自适应 | `drawable-*/ic_launcher_background.png`（108–432）+ 透明前景 + `mipmap-anydpi-v26/launcher_icon.xml` | 内容缩到 0.62，四周边缘 clamp；前景全透明 |
| HarmonyOS | `logo.jpg`（512）+ 分层 `background.png`/`foreground.png`（1024） | 启动图直接缩放；分层背景 = 0.62 + clamp，前景透明 |
| 应用内 | `assets/icon/logo.png`（256） | 直接缩放 |

### 3.1 为什么是 0.62

Android 自适应画布是 108dp，launcher 只显示中央 72dp（66.7%），保证可见区是 66dp 圆（61.1%）。

- `0.667`（72/108）：整张方图刚好铺满 72dp 可视区，但圆形遮罩会裁掉底部文字的两角（实测 OneT 白色像素 94.8% 在圈内）；
- `0.65`：OneT 97.5% 在圈内，仍有轻微裁切；
- `0.62`：OneT 100% 在圈内，主体线性尺寸只小 4.6%。

所以 `ADAPTIVE_SAFE = 0.62`。0.62 的内容比 72dp 可视区小，四周会露出约 5% 的边缘 clamp；这部分在 72dp 内是图边缘颜色的拉伸，正常显示下很淡。

### 3.2 边缘延伸（edge clamp）

`edge_extend()` 把母版缩到 `scale` 后居中，四周用最外圈像素向外拉伸填满。

- 不用纯色：纯色会在 72dp 边缘露出一圈色环；
- 不用镜像：这张图的边缘有角色/文字/装饰，镜像会把它们复制到出血区；
- clamp 对平滑渐变最自然；如果换一张边缘细节很多的母版，可能需要改用模糊背景或重新设计出血。

出血区（72dp 外）正常不可见，只用于 launcher 的视差/放大。

### 3.3 Android 自适应

- 背景层：`ic_launcher_background.png`，108dp（108/162/216/324/432 px），内容 0.62 + clamp；
- 前景层：`ic_launcher_foreground.png`，全透明；
- XML：`mipmap-anydpi-v26/launcher_icon.xml`，`background=@drawable/ic_launcher_background`，`foreground=@drawable/ic_launcher_foreground`。

没有抠底、没有拍平：背景层直接承载整张图，launcher 遮罩裁中间 72dp。`values/colors.xml` 里的 `ic_launcher_background` 颜色已不再被引用，可后续删除。

### 3.4 iOS / macOS

按 `Contents.json` 的 filename/size/scale 直接缩放，输出不透明 RGB 方块。iOS 自己套 squircle；关键内容避开四角。不再做“拍平到边框色”。

### 3.5 Web

- `favicon.png`、`Icon-192.png`、`Icon-512.png`：直接缩放；
- `Icon-maskable-192/512.png`：内容缩到 0.80，四周 clamp。maskable 的安全区是 80% 圆，0.80 内容正好内接；圆外是图边缘颜色。

### 3.6 HarmonyOS

- `ohos/entry/src/main/resources/base/media/logo.jpg`：启动窗口，512 直接缩放；
- `ohos/AppScope/resources/base/media/background.png`：分层背景，1024，内容 0.62 + clamp；
- `ohos/AppScope/resources/base/media/foreground.png`：全透明；
- `layered_image.json` 不变（`$media:background` / `$media:foreground`）。

OHOS 分层背景同样用 0.62。如果真机上方形边界明显，可把 OHOS 单独调到 0.72（更贴遮罩，但底部文字可能被裁）。

## 4. 验证

### 4.1 尺寸与引用

脚本输出会列出每个平台的图标数量。确认：

- iOS 19 张、macOS 10 张、Web 5 张、Android 传统 5 张、Android 自适应 5 个背景 + 5 个透明前景、OHOS 3 个；
- `mipmap-anydpi-v26/launcher_icon.xml` 引用 `@drawable/ic_launcher_background` 和 `@drawable/ic_launcher_foreground`；
- `AndroidManifest.xml` 的 `android:icon="@mipmap/launcher_icon"` 不变。

### 4.2 真机/模拟器

- Android：Asset Studio 或不同 launcher 的圆/方/圆角遮罩各看一遍；重点看 72dp 内的文字是否完整、边缘有没有色环。
- Web：Chrome DevTools → Application → Manifest，检查 maskable 预览。
- iOS：模拟器/真机看 squircle 下四角。
- OHOS：真机/预览器看分层图标的遮罩。

### 4.3 可选：检查 APK 资源

```bash
AAPT2=$(ls $ANDROID_HOME/build-tools/*/aapt2.exe | tail -1)
"$AAPT2" dump resources build/app/outputs/flutter-apk/app-release.apk \
  | grep -E "ic_launcher_background|ic_launcher_foreground"
```

应看到 `drawable/ic_launcher_background` 和 `drawable/ic_launcher_foreground` 的 5 个密度。

## 5. 调参

| 常量 | 作用 |
| --- | --- |
| `ADAPTIVE_SAFE` | Android 自适应/OHOS 分层的内容缩放，默认 0.62 |
| `WEB_MASKABLE_SAFE` | Web maskable 内容缩放，默认 0.80 |
| `ANDROID_ADAPTIVE` | 自适应背景的密度与像素尺寸 |
| `ANDROID_LEGACY` | 传统 mipmap 的密度与像素尺寸 |
| `edge_extend` | 出血填充算法（clamp） |

改 `ADAPTIVE_SAFE` 后重跑脚本即可。0.62 是“圆形遮罩下 OneT 完整”的阈值；0.667 会让文字两角被裁。

## 6. 常见问题

**母版校验失败：not fully opaque。** 母版有透明像素（透明边、圆角、阴影）。用满幅方图；旧徽章母版不再支持。

**圆形遮罩下文字被裁。** 减小 `ADAPTIVE_SAFE`（0.62 → 0.60），或把文字移进 66dp 安全圆。

**72dp 边缘有一圈淡色。** 这是 0.62 内容外的 clamp 出血；如果明显，检查母版边缘是否有高对比装饰，或改用模糊背景填充。

**为什么不抠底/拍平了？** 抠底只对“纯色底 + 图形”的旧徽章成立；满幅渐变图没有单一底色，抠底会打洞。新流水线直接把整张图当背景层。

**还要跑 flutter_launcher_icons 吗？** 不用。脚本现在生成 Android 传统 mipmap；`pubspec.yaml` 的配置是遗留，可删除。

**重跑后需要重新签名吗？** 不需要。本流水线只改写图标资源，不触碰签名配置。
