# SWFPlayer 播放接口

[接入示例](../README.md) · [独立计时](TIMELINE.md) · [补帧和预编译](PERFORMANCE.md)

| 调用 | 行为 |
|---|---|
| `load_movie(path)` | 读取可信本地文件并停在第 1 帧。读取或首帧生成失败返回 false，保留原动画 |
| `load_prepared(asset)` | 加载预编译资源，详见[预编译](PERFORMANCE.md) |
| `goto_sample(frame, phase)` | 定位到指定帧的子帧并暂停，phase 取值为 [0, 1) |
| `set_symbol_texture(id, texture, rect)` | 替换指定元件的贴图，传 null 恢复，见[换图限制](EFFECTS.md) |
| `bake_static_symbol(id)` | 将静态子树烘焙为贴图 |
| `set_symbol_sheet(id, sheet)` | 使用动画帧图集，传 null 恢复实时绘制 |
| `get_pool_stats()` | 查看滤镜画布复用情况 |
| `play() / pause()` | 从当前位置继续或暂停，保留不足一帧的进度 |
| `goto_and_play(30)` | 跳到第 30 帧，按全片范围继续播放 |
| `goto_and_stop(15)` | 立即显示第 15 帧并暂停 |
| `play_label("bloom")` | 播放到下一个标签之前。loop 为 true 时在片段内循环 |
| `play_label("bloom", false)` | 从标签播到文件末尾，循环时回到该标签 |
| `stop() / unload_movie()` | 回到全片首帧并暂停，或卸载文件并释放绘制节点 |
| `get_labels() / is_playing()` | 取得标签到帧号的字典副本或查询播放状态 |

帧号从 1 起。越界与未知标签会返回 false 并发出 playback_error。支持 loop、speed_scale、current_frame、total_frames、frame_rate、stage_rect。另有 movie_loaded、frame_changed、animation_looped、animation_finished 信号。一次前进多帧时只通知最终帧，跨多圈仅通知一次。手动推进可先 set_process(false)，再调用 advance(seconds)。
