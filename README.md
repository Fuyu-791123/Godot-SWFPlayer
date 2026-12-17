# SWFPlayer · Godot 4 原生矢量动画实验

[混合渲染 · Animated sprite sheets](SHEETS.md)

[滤镜画布复用、时间轴补帧、预编译与测试 · Performance guide](PERFORMANCE.md)

A GDScript Node2D for playing a subset of SWF vector animations in Godot 4. Open project.godot and press F5. Includes two original demos and two rendering test movies. Tested on Windows with Godot 4.7.2. Use trusted files only.

![双星环绕演示](preview.png)

[位图、描边、静态烘焙、滤镜、渐变变形、遮罩、局部换图与 AIR 白屏排查](EFFECTS.md) · [Offline SWF inspector](tools/inspect_swf.py)

## 快速开始

用 Godot 4.7.2 导入 project.godot 后按 F5。两个示例均为原创 SWF。用空格播放或暂停，用左右键逐帧步进。拖动进度条会暂停并显示对应帧。右侧的英文按钮是文件内的真实标签。

## 在自己的工程使用

复制 addons/swf_player 目录和所需的 .swf 文件。播放器是可直接实例化的 Node2D。导出项目时在非资源文件的包含过滤器中加入 *.swf。此版只在桌面开发环境验证。

```gdscript
extends Node2D

var player := SWFPlayer.new()

func _ready():
    add_child(player)
    if not player.load_movie("res://examples/orbit.swf"):
        push_error(player.last_error)
        return
    player.play()
```

如果编辑器还没扫描到全局类型，可用 preload("res://addons/swf_player/swf_player.gd").new() 创建。播放位置使用文件内的舞台坐标。可通过父节点自由定位和缩放。

| 调用 | 行为 |
|---|---|
| load_movie(path) | 读取可信本地文件并停在第 1 帧。读取或首帧生成失败返回 false，保留原动画 |
| play() / pause() | 从当前位置继续或暂停，保留不足一帧的进度 |
| goto_and_play(30) | 跳到第 30 帧，按全片范围继续播放 |
| goto_and_stop(15) | 立即显示第 15 帧并暂停 |
| play_label("bloom") | 播放到下一个标签之前。loop 为 true 时在片段内循环 |
| play_label("bloom", false) | 从标签播到文件末尾，循环时回到该标签 |
| stop() / unload_movie() | 回到全片首帧并暂停，或卸载文件并释放绘制节点 |
| get_labels() / is_playing() | 取得标签到帧号的字典副本或查询播放状态 |

帧号从 1 起。越界与未知标签会返回 false 并发出 playback_error。支持 loop、speed_scale、current_frame、total_frames、frame_rate、stage_rect。另有 movie_loaded、frame_changed、animation_looped、animation_finished 信号。一次前进多帧时只通知最终帧，跨多圈仅通知一次。手动推进可先 set_process(false)，再调用 advance(seconds)。

## 子动画在父级循环时漏帧？

如果单帧舞台里的元件不动，或两帧舞台里的三帧动画一直只播前两帧，可以在加载前设置 `player.keep_live_sprite_phase_on_wrap = true`。该实验选项默认关闭，适用于无脚本、未声明 AS3 的动画。详见[实例计时、预编译兼容性和复现步骤](TIMELINE.md)。

## 适用范围

- 受控的 FWS 和 CWS 文件，最大 16 MiB。读取根时间轴、帧标签、PlaceObject2、部分 PlaceObject3、RemoveObject2、DefineSprite 嵌套和乘法颜色变换。子时间轴按父帧采样，不模拟独立脚本时钟。
- 支持部分带圆头描边的纯色、线性和径向渐变形状，以及纯色和渐变 DefineMorphShape。形状转换为三角网格，变形按元件和比例缓存，最多保留 96 个姿态。
- 支持 JPEG2/3、部分 Lossless2、位图填充、静态子元件烘焙、滤色和加法混合、部分嵌套遮罩、GPU 颜色矩阵、近似模糊和发光、按元件替换局部贴图。详见 [样例及限制](EFFECTS.md)。
- 没有 ActionScript 虚拟机。尚不支持全部位图格式、文本、声音、复杂混合或全部 SWF 标签。仅加载可信来源、经过验证的素材，避免直接处理第三方上传的文件。
- 本项目是独立的矢量动画播放器。视频里的世界树使用游戏专用的位图读取器，游戏代码及素材不在本仓库内。

## 复现

- examples/sample.py 用 Python 标准库生成两个样例。播放无需 Python。
- orbit.swf 是 24 fps、96 帧 CWS，标签 bloom、return。satellite.swf 是 30 fps、120 帧 FWS，含子精灵、旋转、移除图层和标签 orbit、eclipse。
- 在工程根目录运行 godot --headless -s tests/api.gd 验证播放接口。用 godot -s tests/ui.gd 模拟点击和拖动，会将两张截图写到Godot 的 user:// 目录。
- godot -s tests/capture.gd 会在 user://preview_frames 输出 540 个 PNG，30 fps，18 秒，重新运行会覆盖同名帧。

## License

[MIT](LICENSE) · Copyright (c) 2026 Fuyu-791123
