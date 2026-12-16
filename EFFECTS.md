# 局部替换、滤镜与 AIR 白屏排查

[滤镜画布复用、时间轴补帧、预编译与测试 · Performance guide](PERFORMANCE.md)

## 先试一个可复现的小样

用 Godot 4.7.2 打开工程。将 README 示例的路径换成 `res://examples/effects.swf`，或在工程目录运行 `godot -s tests/effects.gd`。此测试需要图形设备，不能加 --headless。第一帧会保存到 user://effects.png。原来的 F5 演示仍然只切换两个主样例。

- 第一行左侧两颗星同时变化轮廓、渐变坐标、色标和颜色。右侧是两个深度遮罩交集内的嵌套精灵，第 3 帧解除遮罩。
- 第二行从左到右为颜色矩阵、模糊、外发光、内发光。
- 第三行依次为焦点径向、镜像和重复渐变。可运行 `python examples/effects.py` 重新生成 SWF。

运行 `godot -s tests/paint.gd` 检查第二个样例 `examples/paint.swf`，会在 user://paint.png 保存实际画面。上排从左到右依次检查 JPEG2 与描边、独立透明通道、调色板平铺、ARGB 解码。下排在红底上检查滤色和加法混合，第二帧移除前景。只有重新生成该样例时需要 Python 和 Pillow（`python examples/paint.py`）。

## 静态元件只画一次

一个精灵在多处重复出现时，可以在准备阶段试用 `await player.bake_static_symbol(id)`。它检查子时间轴，使用一次离屏绘制和读回，自动计算局部矩形并在当前影片中共享这张图。成功后外部的移动、缩放、遮罩和滤镜仍由各自的摆放记录控制。调用 `player.set_symbol_texture(id, null)` 恢复矢量子树。

~~~gdscript
if player.load_movie("res://examples/effects.swf"):
    if await player.bake_static_symbol(4):
        player.play()
~~~

必须使用有图形设备的场景树。请在加载阶段等待完成，避免播放中执行读回。仅接受没有替换项和背景混合、所有子时间轴均为单帧的精灵。烘焙后是静态快照，修改下层元件前请恢复原树。放大、半透明边缘与父级颜色变换可能出现差异。对简单元件，读回和额外显存可能得不偿失。

## 只换一部分画面

适合把某个复杂元件预先画成一张透明贴图，其余图层继续沿用 SWF 的位置、缩放、遮罩和时间轴。以下例子在已经加入场景的 player 上运行。

~~~gdscript
var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
img.fill(Color.DEEP_SKY_BLUE)
var patch := ImageTexture.create_from_image(img)
var box := Rect2(-80, -80, 160, 160)
if player.load_movie("res://examples/effects.swf"):
    player.set_symbol_texture(4, patch, box)
    player.goto_and_stop(3)
    # 需要恢复原元件时调用 player.set_symbol_texture(4, null)
~~~

编号是文件内的 character ID，同一编号出现的所有位置一起替换。矩形单位为元件本地像素，左上角可为负值。运行时省略矩形将使用纹理原尺寸、左上角对齐原点。可由宿主主动更新纹理。更换影片会清空旧替换表。

若元件本身不能解码，可在加载时指定 `player.load_movie(path, {4: [patch, box]})`。这样会跳过该编号的形状、变形或精灵定义。恢复需要重新加载原文件。该模式要求外部明确提供元件编号与纹理，不能自动生成缺失的画面，也不能跳过文件中其他不支持的独立定义、脚本或未知标签。

## 支持范围和成本

- 静态形状支持普通颜色插值的线性、径向、焦点径向渐变（焦点严格在圆内），可用 pad、reflect、repeat。DefineMorphShape 支持纯色和普通 pad 线性、径向渐变。矩阵按分量插值，奇异矩阵会拒绝。未实现线性 RGB 模式或完整 DefineMorphShape2。
- 支持 DefineBitsJPEG2、JPEG3（含独立 zlib alpha）及 DefineBitsLossless2 的索引色与 ARGB。可用 64–67 号位图填充，平铺边界的平滑采样可能有接缝。只处理可信文件，单张最多 4,194,304 像素，合计最多 16,777,216 像素。JPEG/PNG 在解码后检查尺寸，不能把限制当作不可信输入的沙箱。
- 描边用三角形近似圆头圆角，支持随图形缩放的非零宽描边。暂不支持斜接、方头、发丝线和不缩放描边。半透明描边的接头可能加深。相邻的大批纯色填充合并绘制。
- PlaceObject2/3 支持 clipDepth，按遮罩渲染后的 alpha 裁切。允许同一时间轴最多 8 层包含关系明确的范围，拒绝交叉范围。半透明遮罩、多个半透明对象重叠、嵌套颜色变换及滤镜顺序可能与 Flash 不同。
- PlaceObject3 支持滤镜列表、普通混合、滤色（4）及加法（8），暂不支持位图缓存等其他扩展标志。滤色按当前背景近似，嵌套在透明离屏组内可能有差异。支持 4×5 颜色矩阵、单次模糊和单次内外发光及挖空效果。模糊与发光使用固定 9×9 采样近似，大半径可能出现采样纹理。支持 RGB 加法偏移，不支持 alpha 加法偏移。
- 只对需要处理的局部建立透明 SubViewport。按影片像素计算边界，缩放后清晰度与原生矢量可能不同。默认每帧限制 48 个离屏目标、累计 4,194,304 像素、单边 4096 像素。超限会报错。桌面复杂样本可在加载前设置 `player.large_effects = true`，上限提高到 96 个目标和 6,291,456 像素，单边限制不变。桌面测试结果不能推算移动端速度，密集光效建议先测显存和帧时间。
- 当前验证环境为 Windows、Godot 4.7.2、Compatibility。测试验证选定像素、换图恢复、遮罩移除和往返跳帧，未宣称与 Flash 全帧像素相同。

## AIR 应用能直接打开吗？

如果内容只依赖本播放器支持的图形和时间轴，来源于 AIR 工程的独立动画也可以尝试。需要 ActionScript 创建舞台内容、读文件、加载外部资源或调用原生扩展的应用无法直接运行。读到尺寸和帧数只说明读到了文件头，白屏本身无法确定具体原因。

用 Python 3.10+ 在本地检查可信文件。无需 Godot 或 AIR，脚本只读取指定文件，不执行其中代码、不访问网络。

~~~sh
python tools/inspect_swf.py examples/effects.swf
python tools/inspect_swf.py Main.swf --descriptor application.xml
python -m unittest discover -s tests -p inspect_test.py
~~~

| 输出 | 如何理解 |
|---|---|
| stage_px / frames | 文件头中的舞台尺寸和根时间轴帧数 |
| scripts | 发现脚本标签或剪辑动作标志。DoABC 也可能来自普通 AS3 文件 |
| possible_air_strings | 脚本字节中出现的名称线索，可能误报或漏报，无法证明实际调用 |
| descriptor | 用户提供的描述文件声明的入口和扩展 ID，不会自动打开入口或验证依赖存在 |
| other_unhandled_tags | 当前播放器未直接支持的标签号。空列表也不能保证具体形状、滤镜和时间轴全部可画 |

工具只扫描 FWS/CWS 的根及嵌套精灵标签，文件和解压数据各限 16 MiB。它不解包 .air，不解析完整 ABC，也不鉴定应用类型。若要排查自己的 AIR 工程，请对照 [AIR SDK 的 initialWindow 文档](https://airsdk.dev/docs/building/application-descriptor-files/elements/initialWindow)，核对 content、应用根目录、相对资源和所需扩展，再用匹配的 AIR 开发环境查看启动错误。反馈问题时可提供脱敏后的诊断结果和有权公开的最小样本。
