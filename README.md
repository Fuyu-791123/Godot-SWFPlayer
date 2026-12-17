# Godot-SWFPlayer

在 Godot 4 中直接播放无脚本 SWF 动画。把播放器作为 `Node2D` 加入场景，就能按帧或标签控制播放、替换局部贴图，也可以把重复绘制的元件烘焙到图集。

A GDScript player for a subset of script-free SWF animations. Tested on Windows with Godot 4.7.2.

[快速开始](#快速开始) · [播放接口](docs/API.md) · [更新记录](docs/CHANGELOG.md) · [样例与测试](docs/TESTING.md) · [MIT](LICENSE)

## 最近加了什么

- **子动画可以独立循环了。** 以前两帧舞台里的三帧动画可能只播红、绿。现在可以让它继续播到蓝色。加载前设置 `player.keep_live_sprite_phase_on_wrap = true`，默认关闭。使用旧预编译资源时，开启前请[重编为 v4](docs/PERFORMANCE.md)。
- **可以只烘焙一个动画元件。** 反复出现的元件用[动画帧图集](docs/SHEETS.md)播放，舞台继续控制位置、缩放和遮罩。
- **可以调整播放成本。** 支持[预编译、滤镜画布复用和 2× / 4× 补帧](docs/PERFORMANCE.md)。补帧默认关闭，开启后原动画时长不变。

![Godot 实时播放 orbit.swf，星形逐渐变为圆形再复原](docs/preview.gif)

[查看双星环绕截图](preview.png) · [下载演示素材 orbit.swf](examples/orbit.swf)

## 现在能做什么

| 需求 | 支持范围 | 从哪里开始 |
|---|---|---|
| 控制播放 | 暂停、逐帧定位、标签分段、变速、循环、手动推进 | [播放接口](docs/API.md) |
| 播放嵌套动画 | 默认按父帧采样，可选按实例计时 | [独立计时](docs/TIMELINE.md) |
| 绘制矢量和位图 | 纯色、渐变、形变、部分圆头描边及位图填充 | [渲染样例](docs/EFFECTS.md) |
| 叠加效果和换图 | 部分遮罩、颜色矩阵、近似模糊和发光、滤色、加法混合、局部贴图替换 | [效果与限制](docs/EFFECTS.md) |
| 减少重复绘制 | 静态元件烘焙、动画帧图集、滤镜画布复用 | [图集示例](docs/SHEETS.md) · [性能指南](docs/PERFORMANCE.md) |
| 排查文件打不开 | 离线检查 SWF 标签、脚本和 AIR 入口 | [检查工具](tools/inspect_swf.py) · [排查步骤](docs/EFFECTS.md) |

**适用范围**　仅加载可信的 FWS / CWS 文件，文件和解压数据各限 16 MiB。播放器不执行 ActionScript，不支持文本、声音或完整的 Flash / AIR 应用。部分位图、混合模式和 SWF 标签尚未支持。

## 快速开始

用 Godot 4.7.2 导入 project.godot 后按 F5。两个示例均为原创 SWF，播放无需 Python。用空格播放或暂停，用左右键逐帧步进。拖动进度条会暂停并显示对应帧。右侧的英文按钮是文件内的真实标签。

### 接入自己的工程

复制 [addons/swf_player](addons/swf_player) 目录和所需的 `.swf` 文件。下面的示例还需复制 [examples/orbit.swf](examples/orbit.swf) 到相同相对路径。播放器是可直接实例化的 Node2D。导出项目时在非资源文件的包含过滤器中加入 `*.swf`。此版只在桌面开发环境验证。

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

## 仓库导航

| 目录 | 内容 |
|---|---|
| [addons/swf_player/](addons/swf_player) | 接入项目需要的播放器脚本和着色器 |
| [examples/](examples) | F5 演示用的 orbit、satellite，以及渲染测试用的 paint、effects 和生成脚本 |
| [tools/](tools) | SWF 离线检查和资源预编译工具 |
| [tests/](tests) | 接口、计时、图形回归和演示操作测试 |
| [docs/](docs) | 使用指南、测试方法和更新记录 |

视频里的世界树使用游戏专用的位图读取器。仓库只包含独立播放器和原创样例，未附带游戏代码或素材。

## License

[MIT](LICENSE) · Copyright (c) 2026 Fuyu-791123
