# 功能更新记录

按合入顺序倒序排列。链接指向各项功能的代码变更。

## 嵌套动画独立计时 · [5b9e91b](https://github.com/Fuyu-791123/Godot-SWFPlayer/commit/5b9e91b17ab4f6600193a81f01eacfddb46ae2c5)

新增默认关闭的实例计时选项。单帧舞台也能带动子动画。预编译格式升级到 v4，已有 v2 资源在默认模式下仍可使用。开启新模式前需重编。[适用范围和测试](TIMELINE.md)

## 动画帧图集 · [4bc6571](https://github.com/Fuyu-791123/Godot-SWFPlayer/commit/4bc65716cdd445901dbc35fe44649b1d03948357)

可以只烘焙反复出现的动画元件，其余部分继续实时绘制。相同画面复用图集单元。[制作和加载](SHEETS.md)

## 补帧、画布复用和预编译 · [ec94713](https://github.com/Fuyu-791123/Godot-SWFPlayer/commit/ec94713ef9e39509d0234a20fc68383767e9afcf)

新增 2× / 4× 采样、滤镜画布池和 Godot 资源预编译。采样率默认 1×，画布池默认开启。[配置指南](PERFORMANCE.md)

## 位图、描边和混合 · [259e957](https://github.com/Fuyu-791123/Godot-SWFPlayer/commit/259e9578f5bfc688b7500b96c3dc30ba87fd997f)

支持部分位图填充、圆头描边、滤色和加法混合，可将静态子树烘焙为贴图。[查看样例](EFFECTS.md)
