## v2.4.3 更新说明

### 超分辨率与画质引擎升级
- **双模式智能超分**：新增 AMD FSR 1.0 + 去色带着色器（`Pili_FSR_Deband.glsl`），非番剧开启超分默认使用 FSR，番剧升级至 Anime4K `Restore_CNN_M + Upscale_CNN_x2_M + AutoDownscalePre_x2`；清理 4 个未用着色器减重约 305 KB。
- **4K 动态适配与硬解联动**：新增 `stream.size` 分辨率监听，4K 片源自动跳过 Anime4K CNN；超分开启自动切换 `mediacodec-copy`，关闭自动恢复零拷贝硬解。
- **libmpv 2K 与 HDR 调优**：补充 `dscale=mitchell`、`correct-downscaling`、`linear-downscaling`、`tone-mapping=bt.2446a`、`gamut-mapping-mode=perceptual`、`hdr-compute-peak=no` 与 `gpu-shader-cache-dir` 着色器缓存。

### 冷启动提速与 2K 列表内存治理
- **启动链路并行化**：将 `main.dart` 动态取色与日志句柄初始化并入 `Future.wait` 并行执行，下载目录初始化延后至首帧后。
- **2K 显存与预览图治理**：列表封面图解码 DPR 限幅至 `2.5x`，大幅降低高分屏解码显存与 GC；进度条雪碧图 `previewCache` 增加 6 张 LRU 上限并在淘汰/退出时主动 `dispose()`。

### 直播内核升级与弹幕合帧
- **Media3 升级与追帧调优**：原生 Media3 升级至 `1.9.4`，精细调优 `DefaultLoadControl`（弱网更快恢复）与 `LiveConfiguration`（延迟偏高时 `1.04x` 平滑追帧不跳画）。
- **高能弹幕 60ms 合帧**：`dm_stream.dart` 引入 60ms 批处理队列，降低高能弹幕潮的 UI 重绘与滚动压力。

### AI 搭子减负与构建修复
- **记忆读写与采样减负**：`PetMemoryStore` 增加同 UP 主记忆去重与 1.5s 防抖落盘，`WatchMemoryRecorder` 跳过暂停态冗余采样并限制已提示集合上限。
- **编译修复**：修复 `gallery_viewer.dart` 中 `LoadingIndicator` 导入符号冲突。
