# 混合渲染 · Animated sprite sheets

Bake a repeated sprite in local coordinates, keep the outer SWF timeline live and share one texture across its instances. Use a trusted source file and a graphical Godot session.

适合反复出现、内部绘制昂贵、显示尺寸接近原尺寸的精灵。先挑一个角色试验。父时间轴仍然控制每个实例的出生、位移、缩放、遮罩和外层滤镜。图集只记录该角色内部画面，按自己的播放年龄选格。相同尺寸和像素的图像复用同一格，各帧单独保存裁切偏移。

## 在开发机烘焙

在已进入场景的 Node 中运行。示例采用仓库原创 satellite.swf 的 4 号精灵。输出文件请使用自己的新路径。

```gdscript
const Sheet = preload("res://addons/swf_player/sprite_sheet.gd")

func build():
    var sheet = Sheet.new()
    if not await sheet.bake(self, "res://examples/satellite.swf", 4, 2):
        push_error(sheet.problem)
        return
    var err = ResourceSaver.save(sheet, "res://satellite_clip.res", ResourceSaver.FLAG_COMPRESS)
    if err != OK:
        push_error(error_string(err))
```

## 播放

```gdscript
const Player = preload("res://addons/swf_player/swf_player.gd")

func _ready():
    var p = Player.new()
    add_child(p)
    p.samples_per_frame = 2
    if not p.load_movie("res://examples/satellite.swf"):
        push_error(p.last_error)
        return
    if not p.set_symbol_sheet(4, load("res://satellite_clip.res")):
        push_warning(p.last_error) # 保留实时绘制
    p.play()
    # 随时调用 p.set_symbol_sheet(4, null) 恢复实时绘制
```

## 适用范围

- 每帧 1、2 或 4 个样本，最多 1024 个样本，单图集最多 4096 × 4096。图集加载后占用显存。烘焙过程逐帧读回，避免放在首次点击或游戏主循环中。
- 不接受依赖外部背景的内部混合模式，也不接受内部有动画的单帧包装精灵。空白格保留时长。烘焙时使用默认预算、完整颜色采样和原始子元件。
- 单张纹理替换优先于图集。图集内部的动态换图需要先恢复实时绘制。只校验角色号与帧数等结构，源文件或渲染实现变化后必须重新生成。不要加载外部提供的 .res。
- 烘焙会改变取样和透明叠加顺序。仔细比对细线、半透明重叠、放大和旋转。保留原始文件的同时增加图集有可能增大安装包。用真实设备测量加载和内存后再决定。
- 图形回归测试运行 `godot -s tests/sheet.gd`，覆盖保存与重载、半帧、跨周期、恢复实时绘制及错误角色。
