# 样例和回归测试

命令从项目根目录运行。播放仓库内的 SWF 无需安装 Python。

## 演示和操作

- examples/sample.py 用 Python 标准库生成两个样例。播放无需 Python。
- orbit.swf 是 24 fps、96 帧 CWS，标签 bloom、return。satellite.swf 是 30 fps、120 帧 FWS，含子精灵、旋转、移除图层和标签 orbit、eclipse。
- 在工程根目录运行 godot --headless -s tests/api.gd 验证播放接口。用 godot -s tests/ui.gd 模拟点击和拖动，会将两张截图写到Godot 的 user:// 目录。
- godot -s tests/capture.gd 会在 user://preview_frames 输出 540 个 PNG，30 fps，18 秒，重新运行会覆盖同名帧。

## 自动检查

无需图形设备，最后一条命令需要 Python 生成临时样本。

```sh
godot --headless -s tests/api.gd
godot --headless -s tests/timeline.gd
python tests/boundaries.py godot
```

[独立计时测试](TIMELINE.md)对照存档中的 Ruffle 参考颜色，包含已知的风车叶尖差异。

以下测试需要图形设备。前两项会向 Godot 的 `user://` 目录写入截图。

```sh
godot -s tests/paint.gd
godot -s tests/effects.gd
godot -s tests/pool.gd
godot -s tests/sheet.gd
```

参考[渲染样例](EFFECTS.md)、[滤镜画布复用](PERFORMANCE.md)和[动画帧图集](SHEETS.md)。
