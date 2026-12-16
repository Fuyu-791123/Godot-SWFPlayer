# 实时滤镜、补帧与预编译

[混合渲染 · Animated sprite sheets](SHEETS.md)

This experimental Godot 4 player can pool nested effect passes, sample intermediate poses and load trusted, precompiled resources. It does not run ActionScript or AIR applications.

## 先选一段最复杂的动画

先固定同一份 SWF、窗口大小、缩放比例和背景，分别用 `pool_effects=false` 和默认设置播放。对照第一帧、强光、半透明叠加、遮罩切入和最后一帧。再与原作品对照。两个渲染路径相似只能说明优化前后接近。

```gdscript
const Player = preload("res://addons/swf_player/swf_player.gd")

func start_clip():
    var p = Player.new()
    add_child(p)
    p.samples_per_frame = 2
    if not p.load_movie("res://examples/effects.swf"):
        push_error(p.last_error)
        return
    p.goto_sample(1, 0.5)  # 暂停在第 1 帧与第 2 帧之间
    p.play()
```

- `samples_per_frame` 默认 1。设为 2 或 4 时，30 fps 素材最多每秒采样 60 或 120 次。需有足够的渲染帧率。慢帧会跳过中间姿态，播放时长不变。整数帧变化时才发出 frame_changed，加载事件沿用原规则。
- `goto_sample(frame, phase)` 使用从 1 开始的帧号，phase 范围为 [0, 1)。末帧保持。对同一深度、角色、出生帧、遮罩范围和混合模式的实例，在嵌套时间轴中插值变换矩阵、形变比例、颜色和兼容滤镜。矩阵逐分量插值可能在大角度旋转时收缩。切镜、跳变或逐帧手绘动画建议保留 1。
- `half_rate_paint=true` 将颜色和滤镜参数的采样位置限制到整帧和半帧，位置和形变仍可四倍采样。不会跳过滤镜绘制。
- DefineMorphShape2 只接受无描边、标志位为零、沿用已支持填充和兼容边序列的文件。普通线性和径向渐变限 pad。复杂线型、任意拓扑变化仍需预渲染。

## 离屏画布

同一帧内将同一层级的滤镜输入放进一张有边距的透明图集。按局部绘制输入判断能否共用区域，子层先渲染，消费该区域的滤镜可不同。跨帧保留画布容量，每帧重新绘制有效区域。不会跨帧假定粒子静止。遇到遮罩、过深嵌套或无法排入图集时自动回到独立画布。原有的总预算检查仍生效。

`get_pool_stats()` 返回当前帧使用的层数 targets、保留容量 pixels 和本帧复用次数 shared。没有池时返回空字典。单边上限 4096，保留容量最多为离屏像素预算的 2 倍。池化可能增加显存，屏幕混合还需复制背景。小设备先测量再启用大预算。若差异不可接受，加载前设置 `pool_effects=false`。

## 把解析和三角化移到构建时

在项目目录运行，输出目录需已存在，目标文件不能重名。

```sh
godot --headless -s tools/compile_movie.gd -- res://examples/effects.swf res://demo_clip.res
```

```gdscript
var clip = preload("res://demo_clip.res")
# p 为已加入场景的播放器
if p.load_prepared(clip):
    p.play()
```

仅加载自己构建的可信 Godot 资源。更新源文件、播放器或引擎后重新生成。导出项目应明确引用 .res，按需排除原始 SWF。大小需对比实际导出包。预编译保存网格、材质、标签和时间轴，形变在加载时重建，运行时仍需绘制滤镜。可复用同一资源，避免改写共享材质。每个实例的播放位置和换图独立。需要解析前替换不支持的角色时，仍用 load_movie 的 replacements。

## 怎么测

```sh
godot -s tests/pool.gd
godot -s tests/effects.gd
godot -s tests/paint.gd
```

使用图形环境。测试覆盖四个示例落盘重载、半帧形变、事件、滤镜共用、平移后的屏幕混合、遮罩回退与释放。评估实际项目时分开记录首次加载、首轮和热运行。截图读回会改变计时，帧间隔另测。先用实际页面缩放检查边缘，再在目标设备连续播放，记录慢帧及内存峰值。
