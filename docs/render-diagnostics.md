# 渲染线程在交还 OpenGL 上下文前完成已接收的命令。

在项目目录运行 `tools/setup-novaflare-render-dependencies.ps1 -Component RenderThreadRepair`。随后运行 `haxelib run lime rebuild windows -64` 或 `haxelib run lime rebuild android`，再构建游戏。Windows、Android、iOS、Linux 和 macOS 的构建流程会安装补丁并重建相应的 Lime 原生库。

Lime 仓库默认分支收到推送后会重建原生库。平台构建成功且发行版二进制发生变化时，CI 会将产物保存在 Actions，并将变化的库和对应校验文件提交到 `ndll/`。发布前会核对默认分支的最新提交，避免回传已经过期的构建。

上下文交接期间，持有上下文的应用线程可以直接执行 GL 调用。上下文暂时不可用时，同步调用会返回失败值。关闭渲染线程会取消尚未开始的命令，窗口资源在正在执行的驱动调用返回后释放。窗口曝光和尺寸变化合并到应用线程的绘制调度，队列满时保留请求，到下一次调度时检查。

OpenFL 的紧密排列 32 位 RGBA 或 BGRA 图像在确认缓冲区范围后复制像素，由渲染线程按提交顺序上传。其他格式和裸指针上传继续使用同步接口。需要查询 GL 结果的操作也继续同步等待。

同步 GL 日志仍可用于定位前一帧交换缓冲区传给主线程的等待。渲染批次使用固定数量的命令容器，`pool_wait` 记录等待空闲容器的时间，分析脚本仍可读取旧版日志中的 `submit_wait`。

上下文交接超时后，前台应用循环定期检查渲染线程是否已释放上下文。确认释放后，应用线程可接回上下文并恢复绘制。设备重置时，应用先派发丢失通知，再等待上下文可用后通知资源重建。

游戏更新和独立绘制分别维护截止时间。回调中调整速率会立即替换对应的截止时间。短暂延迟允许下一轮事件循环补跑一次更新，较长延迟从当前时刻排期。独立绘制会跳过过期帧。关闭独立绘制后，定时绘制随游戏更新派发。绘制回调使用浮点毫秒计算间隔，亚毫秒间隔仍会传给动画与脚本。

Windows、Linux、macOS 和 Android 在 SDL 确认开启 VSync 且使用 OpenGL 渲染线程时，上一批绘制完成后才开始下一次绘制派发。上一批仍在处理时，Lime 会保留待重试的绘制请求。跟随更新的绘制可在上一批完成后重试，同一次更新最多派发一次常规绘制。当已有绘制等待重试时，应用线程在前一批完成或下一次逻辑更新截止时醒来，单次最多等待 8 毫秒，以便及时处理 SDL 窗口和输入事件。iOS 通过 UIKit 的屏幕刷新回调检查队列。OpenGL 同步查询和渲染命令保持原提交顺序。

OpenFL 在广播中允许监听对象自行移除。相邻监听对象仍可接收当前事件，每个监听对象收到自己的事件目标。OpenFL 动画使用相邻定时绘制回调之间的时间差，窗口生命周期切换会重置计时。

渲染线程持有上下文时会提前分配一批缓冲区名称。应用创建缓冲区时优先使用已有名称，库存不足时走同步分配。可设定 `NOVAFLARE_BUFFER_NAME_RESERVE=0` 对比缓存开启和关闭时的 `lime_gl_create_buffer` 等待。纹理读回、查询和其他需要驱动结果的 GL 操作仍保持顺序并同步返回。

应用仅在当前 OpenGL 上下文成功设置交换间隔后记录新的 VSync 值。修改渲染帧率不会重新开启独立绘制。核对锁帧时同时查看 `swap_interval`、`split_render`、更新与绘制周期，以及窗口焦点。 [Windows 渲染线程回归测试](../tools/tests/render-thread/README.md) [Windows 绘制节奏回归测试](../tools/tests/render-cadence/README.md)

OpenFL 的原生四边形绘制会复用 CPU 顶点容量，只上传本帧实际使用的顶点前缀。三角形、Tilemap 和浏览器继续通过各自的上传入口。

全局滤镜只有一个颜色矩阵时，Flixel 在矩阵内容和已安装的滤镜未变时复用现有滤镜。脚本可修改矩阵或重新提交滤镜，其他滤镜继续按更新节奏提交。

在 Windows 上重建 Lime 后，运行以下命令检查图形缩小后的上传字节数、缓冲区复用和像素结果。测试会额外执行一次完整容量上传，打印两种上传方式的字节数。

```powershell
$env:SHOW_CONSOLE = '1'
haxelib run lime build tools/tests/render-geometry/Project.xml windows -64
& ./_build/render-geometry-test/windows/bin/NovaFlareRenderGeometryTest.exe
```

# 逐帧诊断使用同一个 Windows 性能计数器。

在项目目录运行 `tools/setup-novaflare-render-dependencies.ps1 -Component Timeline`，然后执行 `haxelib run lime rebuild windows -64`。用 `SHOW_CONSOLE=1` 重新构建游戏，并确认 Windows 产物目录装入了新生成的 `lime.ndll`。Immix 暂停计时随游戏的 hxcpp 编译进入可执行文件，Lime 负责采集 SDL 和 OpenGL 的时间戳。存档和模组目录由独立采样脚本创建。

```powershell
& .\tools\sample-novaflare-gameplay-timeline.ps1 `
    -Executable '<frozen runtime>/NovaFlare Engine.exe' `
    -RunDirectory '<new run directory>' `
    -RenderThread 0 -UpdateRate 240 -DrawRate 1200 -SplitRender 1
```

采样脚本从 MILF Hard 伴奏启动处计时 135 秒，使用难度索引 2 和机器人演奏。`capture.json` 记录启用的环境变量、可执行文件与 `lime.ndll` 的 SHA-256、退出状态，以及歌曲和采样边界的原始计数。`frame-timeline.csv` 记录更新、生成 OpenGL 命令、同步等待、队列深度、GL 命令执行、实际 `SDL_GL_SwapWindow` 的调用区间和窗口焦点。`gc-pauses-qpc.csv` 记录 Immix 暂停区间。`clock` 行的 `value` 是每秒计数，两个 CSV 的计数可以直接比较。游戏线程和渲染线程把帧时间线数据交给后台写入，应用退出时排空。分析器检查异步时间线的结束记录，并拒绝丢失数据的采样。尾部窗口焦点由 SDL 事件与 `process-samples.csv` 一同核对。

普通游戏默认打开垂直同步。准备支持运行时切换的构建时，执行 `tools/setup-novaflare-render-dependencies.ps1 -Component VSync`，用 `haxelib run lime rebuild windows -64` 或 `haxelib run lime rebuild android` 更新相应平台的 Lime 原生产物，再构建游戏。独立 Windows 采样默认传入 `-VSync 0`，可用 `-VSync 1` 测量开启档。脚本在采样区间核对 SDL 实际交换间隔，报告用 `vsync_measured` 标记是否测得。旧程序缺少交换间隔记录时，该值为 `false`。

「图形设置」中的「帧数稳定」在电脑和 Android 上可用，默认关闭。开启后，前台会立即增加主动等待的时间。Lime 根据当前 TPS 计算起始等待预算。当等待返回晚于更新时限时，Lime 会加长主动等待，最多占用当前更新周期剩余的时间。连续累积一秒的准时等待后，预算逐步回到起始值。常规等待与垂直同步等待共用这套调度，后者会在绘制完成后提前返回。这个开关不调整 TPS 上限，也不依赖 Android「性能提示」。额外 CPU 占用取决于等待预算与每次更新完成后剩余的时间。

执行 `tools/setup-novaflare-render-dependencies.ps1 -Component FocusCadence` 安装 Flixel 的失焦帧率补丁，然后重新构建游戏。测试自动暂停的失焦与恢复行为时，从普通游戏启动，留空 `NOVAFLARE_UPDATE_RATE` 和 `NOVAFLARE_DRAW_RATE`，分别观察 SDL 更新和绘制周期。安装移动虚拟指针的触摸事件过滤时，执行 `tools/setup-novaflare-render-dependencies.ps1 -Component VirtualPointer`，并重建移动端 Lime 和游戏。

FPS 面板的数值刷新间隔可在图形设置中调整，默认 100 毫秒，范围为 100 到 2000 毫秒。展开的开发者折线图每 100 毫秒绘制一次，CPU 每 500 毫秒采样一次，内存每秒采样一次。CPU 占用按一个核心的容量计算，用采样窗口内游戏进程各线程累计的 CPU 时间除以实际经过的时间。进程用满一个核心时显示 100%，超过一个核心时显示上限仍为 100%。GPU 使用异步 OpenGL 计时结果，计时区间在交换缓冲区前结束，分母取对应的实际换帧间隔。CPU 和 GPU 的文字各自随占用升高从绿色过渡到红色。启用 GPU 计时需要安装 `RenderThreadRepair` 依赖补丁并重建 Lime。使用底部 `Prev`、`Next` 切换图表。切换游戏界面时保留选中的图表，采样暂时中断时用 `—` 显示当前值，恢复采样后继续绘制。

在 Origin 开启 `Trace Console` 时，NovaFlare 的共用 FPS 面板自动展开折线图。面板隐藏时保持隐藏。

Source 歌曲和两种铺面试玩按顺序补发卡顿期间跨过的步进和拍点。步进是四分之一拍，计数从 0 起，回调从第 1 步起。主动跳转或音频时钟重新对齐时，下一次更新从新位置继续。谱面事件仍根据自己的时间戳触发。

Android 关闭自动暂停时，游戏切到后台会保存伴奏位置并暂停歌曲音轨。回到前台后，游戏在首次更新时恢复有效的音轨并以保存的位置重新启动谱面时钟。验证时可在歌曲进行中回到桌面，停留超过 30 秒后返回，再观察伴奏、人声、人物动作和随后触发的事件是否从离开的位置继续。

Android 可同时按音量加减键开关虚拟指针。点面板里的 `Layout`，或在输入设置选择 `Pointer Layout`，即可打开布局编辑器。用 `Keys` 选键，再按 `Add` 创建按钮。拖动按钮调整位置，用 `Size` 和 `Alpha` 调整选中按钮，用 `Dock` 将编辑工具栏移到另一侧。恢复默认后，鼠标左右键位于左侧，滚轮位于右侧。固定工具栏有触控优先权，重叠按钮会显示在工具栏上方。`Save` 将布局保存在本机，`Cancel` 放弃草稿。

运行 `tools/setup-novaflare-render-dependencies.ps1 -Component RenderState` 安装渲染状态优化，再重建 Lime 和游戏。每批命令仍会提交第一次视口和纹理单元设置。纹理的过滤、寻址和多级纹理生成继续由 OpenFL 设置。

依赖安装脚本会在 Lime 的 `project/Build.xml` 登记 `RenderThread.h`。头文件变更后，hxcpp 会重新编译使用它的六个编译单元，避免增量链接混入旧布局的对象文件。

普通采样的 `gc-pauses-qpc.csv` 保持六列。需要记录 Immix 阶段时，运行 `tools/setup-novaflare-render-dependencies.ps1 -Component GcBreakdown`，重新构建 Windows 游戏，再给采样命令加上 `-GcBreakdown`。该开关设置 `NOVAFLARE_GC_BREAKDOWN=1`，日志额外记录线程就绪、根与线程栈扫描、标记遍历、终结器、回收、碎片整理、释放线程及收集时的堆状态。`*_ticks` 使用同一 QPC 时钟。给采样命令加上 `-HaxePerfTrace` 可开启 Stage、Flixel 和 OpenFL 的细分日志。采样脚本在后台排空游戏输出管道，进程退出后保存原始日志。给采样命令加上 `-PreferencesFile '<funkin.sol>'` 可复制指定存档到隔离环境。采集清单记录复制字节的 SHA-256。

普通 Windows 和 Android 构建需要先运行 `tools/setup-novaflare-render-dependencies.ps1 -Component GenerationalGC`。项目固定的 NovaFlare hxcpp `c349423` 内置分代 GC、块回收和数组标记修改，脚本会检查相关源码。使用 `3f50506` 或 `ac2af3c` 时，脚本仍安装对应补丁。首次启用这一构建配置时，重新生成应用 C++ 并重新编译所有使用 hxcpp 布局的编译单元。`HXCPP_GC_GENERATIONAL` 会同时编译分配布局和写屏障。选项默认关闭，关闭时 Immix 使用全堆收集，已编译的分配布局和写屏障仍会使用。退出设置页面时保存，下次启动从 `funkin.sol` 读取并应用。NovaGC 和其他平台的构建不显示此选项。

Windows、Android、iOS、Linux 和 macOS 的 Immix 构建通过 `-Component ImmixReclaim` 准备全量块回收优化。全量回收读取对象起点位图，只检查登记了对象起点的位置，并按这一轮的标记更新位图和存活字节数。手动安装补丁后需重建游戏的原生可执行文件。使用 `-GcBreakdown` 采样时，可在 `full_reclaim=1` 的记录中用 `reclaim_ticks` 比较块回收阶段。

Android ARM64 构建通过 `-Component ImmixMark` 准备数组标记优化。每次扫描对象数组时读取一次当前 GC 标记掩码，标记条件与对象晋升逻辑沿用 Immix 的原有规则。补丁随应用原生库重编生效。

Lime 在首次交换缓冲区和窗口尺寸或显示器变化时记录 `window_size` 与 `drawable_size`。`display_dpi_milli` 记录可获得的水平和垂直显示 DPI，每单位表示千分之一 DPI。`capture.json` 另记录歌曲开始时的 Win32 客户区和窗口 DPI。硬件查询在歌曲启动后创建，开始时可看到驱动为当前进程建立的计数器实例。GPU 峰值报告仅使用该进程存在对应计数器的样本。

`render_commands` 的 `value` 关联最近一次更新，`auxiliary` 标识是否使用渲染线程。`queue` 的 `value` 是包括当前提交在内的待处理批次数，`auxiliary` 是该批 OpenGL 命令数。`queue`、`driver_batch` 和同步调用按 `batch` 关联。`phase` 指示批次在更新还是绘制阶段提交。已有命令待提交时跨越阶段，记录附带 `_mixed`。`driver_batch` 包含该批内的 SDL 交换缓冲区时间。`gpu_elapsed` 的 `value` 是两条 OpenGL GPU 时间戳的纳秒差，日志行的计数表示取到该结果的 CPU 时间。显示器实际呈现需要另行采集 Windows 图形与桌面合成事件。

采样脚本使用 Python 3.10 或更新版本生成 `frame-summary.json`。可用 `-PythonExecutable` 指定解释器路径。报告包括更新帧、绘制派发与交换缓冲区的延迟分位数、长帧重叠阶段、焦点、资源峰值以及伴奏结束后的采样覆盖。`long_update_gaps` 按相邻两次更新的起点记录长间隔，`overlaps_recorded_gc` 标记该间隔是否与已记录的 Immix 暂停相交。`phase_overlap_ms` 列出各阶段独立重叠的时长，同一段时间可同时属于多个阶段。另行运行 `python tools/analyze-novaflare-frame-timeline.py '<run directory>'` 时，可以加 `--song-only` 限制到伴奏结束，或用 `--long-gap-ms` 调整列入报告的交换间隔。

`coverage` 按帧编号统计更新、绘制派发和交换返回序列内部的编号间隔。绘制与交换以及交换与 GPU 时间戳分别按帧编号匹配。报告区分采样窗内匹配、原日志中处于采样窗外的匹配和原日志无匹配，并单独列出 GPU 查询积压的记录数。

给 Windows 采样命令加上 `-PresentMonExecutable '<local signed PresentMon 2.6.0 executable>'`，即可同时采集 Windows 图形事件。采样目录保留 `presentmon.csv`、控制台日志和 `capture.json` 中的命令及会话状态。`frame-summary.json` 按交换链和呈现模式统计两个端点均在采样窗内的显示区间，单独记录未显示的提交、缺失值和截断行。显示时间来自 Windows ETW 事件，光学扫描输出需要外部硬件测量。

有效的 PresentMon 采样要求目标进程的呈现记录从采样窗开始前延续到至少窗口结束前 100 毫秒。存在截断尾行时，最后一条有效目标记录还须到达采样窗结束。采样排除有中间坏行、明确 ETW 丢失或呈现记录溢出的运行。PresentMon 未报告的丢失计数为 `null`。零显示延迟单独计为未解析的显示时间。

用 `-Dnovaflare_transition_trace` 重新构建 Windows 游戏，再用相同的独立采样脚本运行，可在 `stdout.log` 读取歌曲结束阶段的 `perf:transition_phase` 区间。`begin_qpc` 和 `end_qpc` 与逐帧 CSV 使用同一个性能计数器。成绩界面分支记录构造、打开请求及菜单音乐准备和播放，回调区间覆盖完整的 `endCallback` 调用。移除玩法 GC 接管后，游戏不再产生 `gameplay_gc_finish` 区间，旧日志仍可读取。

一条成绩的游玩次数、排名和击键记录一起写入存档。`perf:ResultsScreen.new` 的 `graph_draw_ms` 记录命中图本身的绘制时间，`graph_ms` 仍从界面构造开始计时。

启用成绩界面时，自由游玩的歌曲在进入玩法时准备菜单音乐。Windows 跟踪记录 `preload_results_music` 区间，可与曲终的 `menu_music_load` 对照。成绩界面播放时仍按当前模组和资源目录解析音乐。

需要追踪 OpenGL 深度附件首次分配时，运行 `tools/setup-novaflare-render-dependencies.ps1 -Component RenderAttachmentTrace`，用 `-Dnovaflare_render_attachment_trace` 重新构建 Windows 游戏，再给采样命令加上 `-RenderAttachmentTrace`。`stdout.log` 中的 `perf:render_attachment_allocation` 记录附件分配区间。`perf:render_attachment` 记录可关联的位图绘制区间、显示对象与父对象，以及缓存位图和滤镜信息。用纹理、帧缓冲区和深度附件编号关联两条记录，并按 QPC 核对区间。只有分配记录时，当前日志未识别出显示对象。

## Windows 采样记录了绘制等待的变化。

在 GTX 1050 上以 1280×720、VSync 开启、目标每秒 240 次更新和 1200 次独立绘制自动游玩 MILF Hard。两次采样使用同一个游戏可执行文件，仅替换 Lime 原生库。两次均保持窗口在前台，交换缓冲区约每秒完成 60 次。

| 歌曲期间的指标 | 优化前 | 等待渲染线程后 |
| --- | ---: | ---: |
| 因上一批绘制未结束而拒绝的派发次数 | 290,650 | 30,787 |
| 交换间隔第 99 百分位 | 26.97 毫秒 | 17.12 毫秒 |
| 超过 33.3 毫秒的交换间隔次数 | 43 | 1 |
| 更新间隔第 99 百分位 | 12.52 毫秒 | 5.87 毫秒 |

对包含成绩保存优化的 Windows 构建使用同样的采样设置。启用音乐预载后，曲终读取菜单音乐的时间从 289.17 毫秒降至 0.13 毫秒，完整曲终回调从 395.09 毫秒降至 92.25 毫秒。进歌前的冷缓存预载耗时 243.28 毫秒。最终成品在歌曲期间每秒完成约 60 次交换，交换间隔第 99 百分位为 17.81 毫秒，更新间隔第 99 百分位为 5.97 毫秒。

Windows 最终原生库通过 15 帧纹理上传和读回测试，以及六项绘制节奏测试。Android ARM64 通过两处 Lime 原生文件的编译器语法检查。Android、Linux、macOS 和 iOS 的运行时性能仍待测量。

# 分辨率选项调整 OpenGL 缓冲区的像素尺寸。

运行 `tools/setup-novaflare-render-dependencies.ps1 -Component Resolution` 后重新构建 Lime 和应用。OpenFL 依赖启用 `nova_stage_render_target`，应用才会切换到渲染缓冲区实现。Windows 保持 1280×720 的逻辑尺寸基准。移动端优先使用有效的主显示器逻辑尺寸。视口和裁剪框根据缓冲区尺寸缩放，指针和触控继续使用舞台坐标。

固定档位给出宽高上限，缓冲区按窗口可绘制像素区域的宽高比等比缩放。1600P 档位上限为 2560×1600。16:9 窗口使用 2560×1440，21:9 窗口使用 2560×1097，4:3 窗口使用 2133×1600。Native、同尺寸档位、分配失败及非 OpenGL 路径直接绘制到窗口。`NOVAFLARE_RENDER_RESOLUTION=640x360` 或 `native` 可单独覆盖测试分辨率。`NOVAFLARE_RENDER_TARGET_TRACE=1` 记录 OpenGL 颜色附件和视口尺寸。OpenGL ES 低于 3.1 时，日志可能只能记录通过完整性检查的目标分配尺寸与实际视口。

窗口尺寸已变化但 SDL 调整尺寸事件尚未送达时，OpenGL 固定档位会在绘制前更新舞台变换、窗口缓冲区和渲染器尺寸。`Event.RENDER` 监听器执行后也会检查窗口尺寸。动态窗口测试可用 `viewport_origin` 检查首个和稳定视口的原点，并用 `viewport` 核对实际颜色附件尺寸。

在常规 Android 包的构建命令中加入 `-Dnovaflare_render_target_trace`，可从 `adb logcat -s trace` 读取 `perf:render_target`。此开关沿用常规包名、应用存储和界面内的分辨率选项。

Windows 视觉验收使用带 `-Dnovaflare_render_snapshot` 的独立构建。设置 `NOVAFLARE_RENDER_SNAPSHOT=1` 后用隔离采样脚本启动。歌曲开始约 8 秒后，采样目录中的 `render-snapshot.ppm` 保存当前合成后的完整窗口画面。可以用 `ffmpeg -i render-snapshot.ppm render-snapshot.png` 转成 PNG。截图日志记录非黑像素数。普通构建直接省去截图逻辑，正式性能对照使用普通构建。

# Android 会话由 SDL 游戏线程管理。

运行 `tools/setup-novaflare-render-dependencies.ps1 -Component Resolution,AndroidHints`，然后执行 `haxelib run lime rebuild android` 和 `haxelib run lime build android -Dnovaflare_render_diagnostics`。构建和安装 `com.NovaFlareEngineNew.renderdiagnostics` 的 APK。该测试包专用的启动参数控制测试，文件和存档使用应用私有目录。

```powershell
adb shell am start -n com.NovaFlareEngineNew.renderdiagnostics/.MainActivity `
    --es nova_song milf --es nova_resolution 640x360 --ez nova_adpf true
adb logcat -s NovaFlareADPF NovaFlareTimeline trace
```

常规 Android 包在「图形设置」提供「性能提示」，默认开启。Origin 和 Codename 启动时读取相同的 NovaFlare 偏好。诊断包使用 `nova_adpf=true` 开启或 `nova_adpf=false` 关闭。会话在 Android API 31 及以上且设备报告支持时创建，包含实际的 SDL 游戏线程和启用的 GL 渲染线程。目标耗时取显示周期和绘制周期中较长的一个，TPS 上限由 SDL 单独安排。实际耗时从绘制派发到当前交换开始，并计入此前的游戏更新时间。统计扣除了可确认发生在当前线程提交完成后的前一帧交换等待。设备不提供会话时使用常规调度。关闭「性能提示」或应用进入后台时关闭会话。


## 2026 年 12 月 5 日的首次对照使用了同一首曲目。

两版均使用 Windows、GTX 1050、1280×720、VSync 开启、渲染线程开启、每秒 240 次更新、独立绘制上限 1200 FPS。两次从伴奏开始记录完整 MILF Hard，机器人演奏，曲目区间约 124.74 秒。帧率以下按 SDL 交换返回次数计算。P99 表示 99% 的样本不超过的时间。

| 指标 | 基线 | 修复版 |
| --- | ---: | ---: |
| 每秒交换返回次数 | 60.05 | 60.05 |
| 每秒逻辑更新次数 | 239.83 | 238.77 |
| 交换返回间隔 P99 | 17.03 ms | 18.50 ms |
| 交换返回间隔最大值 | 33.12 ms | 38.87 ms |
| 命令排队 P99 | 0.089 ms | 0.089 ms |
| 缓冲区创建同步等待 | 81 次 / 47.51 ms | 0 次 / 0 ms |
| 全部渲染阶段同步 GL 等待 | 178 次 / 80.93 ms | 100 次 / 449.43 ms |

固定版累计同步等待主要增加在 uniform 位置查询和纹理创建。本轮交换间隔最长的帧在进入 SDL 交换调用前有 31.60 ms 的驱动批次，尚需隔离驱动与绘制工作量的变化来确认原因。同一修复版的实机回归分别开启和关闭缓冲区名称预分配。两次都通过 15 帧纹理及缓冲区检查，新增的缓冲区创建验证让同步次数可直接对照，关闭时为 192 次，开启后为 2 次。跟随更新的 VSync 实机回归在两版均于两秒完成 120 次更新与 120 次绘制。用受控渲染队列复现上一批未完成时，基线丢弃当次绘制，修复版会在队列腾空后补绘。

## 前台重测为本轮优化提供了基准。

首次固定版采样可能受到测试期间的外部操作影响。旧时间线保留用于定位长帧。交换返回间隔最长的帧在交换调用前，渲染线程执行同一批命令的时间为 31.59 ms。旧记录在最慢区间两端包含逐项标记，两端之间缺少逐条命令和操作系统调度记录。

使用同一个固定版 EXE 和 Lime 动态库，关闭和开启缓冲区名称预分配各采一次。每次记录包含完整的 MILF Hard，采样全程保持游戏窗口在前台。关闭时歌曲交换返回间隔 P99 为 17.59 ms，开启时为 17.38 ms。后续对比用开启预分配的重测作为基准。

`tools/sample-novaflare-gameplay-timeline.ps1` 的 `-BufferNameReserve` 和 `-TextureNameReserve` 可以使用 `0` 禁用或 `1` 启用相应预分配。未指定时由 Lime 使用默认设置。Lime 在渲染线程空闲时补充对象名称，记录中的 `queue` 测量从提交命令到渲染线程开始处理的等待时间。

`-DriverTrace` 为 Windows 诊断采样额外记录超过约 0.5 ms 的命令区间、命令在批次内的位置和相对于同一 Lime 二进制模块的地址。逐批次 CPU 周期记录包含 SDL 交换调用，操作系统线程 ID 可与系统调度跟踪关联。CPU 周期和经过的毫秒分别记录。测量帧率和帧时间时省略 `-DriverTrace`，避免逐命令计时开销进入对照结果。

批量查询在程序链接后一次取得缺少的 uniform 和 attribute 位置，缓存未使用名称的合法返回值。同步 GL 等待包含该请求提交时一起发送的命令及线程等待，因此报告按同步请求的名称分组。


## 优化版减少了应用线程等待 OpenGL 的时间。

Windows 优化版和前台基准使用相同的 GTX 1050、1280×720、VSync、240 次每秒更新目标和 1200 FPS 独立绘制上限。两次均从前台记录完整的 MILF Hard，测量区间约 124.74 秒。正式对照关闭逐命令测时。帧率按每秒 SDL 交换返回次数计算。

| 全曲指标 | 基准，缓冲区预分配开启 | 优化版 |
| --- | ---: | ---: |
| 交换返回次数每秒 | 60.05 | 60.05 |
| 交换返回间隔 P50 | 16.65 ms | 16.65 ms |
| 交换返回间隔 P99 | 17.38 ms | 17.12 ms |
| 交换返回间隔最大值 | 44.72 ms | 33.17 ms |
| 超过 33.3 ms 的交换返回间隔 | 3 | 0 |
| 逻辑更新次数每秒 | 237.55 | 239.99 |
| 更新间隔 P99 | 6.34 ms | 5.89 ms |
| 最后一个渲染批次开始到进入 SDL 交换的 P99 | 1.72 ms | 1.52 ms |
| 最后一个渲染批次开始到进入 SDL 交换超过 12 ms 的次数 | 5 | 26 |
| 渲染命令排队 P99 | 0.0854 ms | 0.0836 ms |
| 渲染命令排队最大值 | 0.51 ms | 14.58 ms |
| uniform 与 attribute 查询同步等待 | 66 次 / 37.08 ms | 1 次 / 0.04 ms |
| 纹理名称创建同步等待 | 20 次 / 31.36 ms | 0 次 |
| 应用线程全部同步 OpenGL 请求 | 101 次 / 69.61 ms | 16 次 / 1.80 ms |

135 秒的完整采样还覆盖成绩界面切换。优化版在曲终后录得 98.15 ms 的交换返回间隔。该间隔中，距上一次交换返回 86.28 ms 后才派发绘制，覆盖的主线程更新耗时 96.73 ms，成绩界面构造日志记录 89 ms。游戏内最长交换间隔为 33.17 ms。

同一优化版 EXE 和 Lime 库开启逐命令测时后单独运行。该次记录的交换间隔 P99 为 18.45 ms。交换前超过 12 ms 的 2,904 个批次中，2,903 个的最长命令都指向 `PackedTextureUpload::operator()`。第 533 帧、第 770 批次从开始执行到进入 SDL 交换耗时 24.35 ms。该批次中的纹理像素上传命令耗时 23.67 ms，SDL 交换耗时 0.05 ms，GPU 计时查询记录 1.48 ms。

以该次采样所用的 Lime 库反汇编确认命令地址。该函数读取像素解包状态并调用 `glTexImage2D`，再恢复状态。本次逐命令记录覆盖整个函数。查询、上传、驱动等待和系统调度在函数内部的分时仍需单独测量。开启逐命令测时的采样用于定位等待，表中的结果来自关闭该测时的采样。

Windows 原生回归在两个预分配设置下均通过 15 帧测试。纹理创建同步请求从 193 次降至 4 次，测试覆盖纹理绑定、上传与读回、OpenGL 上下文切换和批量着色器位置查询。


## 《Sour》Hard 的对照记录了模组场景下的帧时间。

给 Windows 采样命令加上 `-Song sour -Difficulty Hard -ModDirectory <WAV 模组目录> -SongSeconds 144`。采样脚本将模组复制到当次运行的隔离目录。两个版本都确认加载了 `WAV` 的 `sour-hard`，谱面、音轨和舞台文件的 SHA-256 一致。

两版使用相同的 GTX 1050、1280×720、VSync、每秒 240 次更新目标和 1200 FPS 独立绘制上限。两次采样均保持前台，以下只统计约 132.16 秒的曲目区间。

| 全曲指标 | 优化前 | 优化版 |
| --- | ---: | ---: |
| 交换返回次数每秒 | 60.06 | 60.05 |
| 交换返回间隔 P99 | 18.45 ms | 18.40 ms |
| 交换返回间隔最大值 | 31.19 ms | 39.04 ms |
| 最后一个渲染批次开始到进入 SDL 交换的 P99 | 15.72 ms | 15.71 ms |
| 应用线程同步 OpenGL 请求 | 61 次 / 245.31 ms | 16 次 / 17.33 ms |

优化版全曲最长帧发生在第 60.27 秒。从最后一个渲染批次开始执行到进入 SDL 交换耗时 33.00 ms，SDL 交换耗时 0.04 ms。这段时间没有重叠的应用线程同步 GL 请求或 GC 暂停。两次正式对照均关闭逐命令测时，最长批次内部的具体命令仍待确认。


## 进歌预加载复用同一次进歌的事件和舞台数据。

开启加载界面后，预扫把已经解析的事件附属文件和舞台交给本次要进入的 `PlayState`。舞台文件只在解析路径一致时复用。稳定磁盘事件文件通过路径和文件版本校验后直接复用。刚改过的文件、虚拟资源和版本校验失配时会读取当前文本，文本一致时复用解析结果。当启动脚本写入新版事件时，玩法会使用新内容。正式事件仍按各自的时间与顺序入队。

Lua 预扫根据资源调用筛选要解析的参数。处理多组事件参数时，如果 `onEvent` 的语法树没有资源调用，预扫跳过对该函数体的逐组求值。

解码完成的图片会进入主线程缓存队列。每次更新最多缓存四张图片，并在两张图片之间检查两毫秒的处理预算。进度在缓存完成后计入，全部任务完成后切换到玩法。

在 Windows 上以同一个 `WAV` 模组的《Sour》Hard 对照，两版均开启加载界面。谱面、音轨、舞台和 Lime 的 SHA-256 一致，播放启动前都缓存了同一组 43 张图片。无丢失的 ETW 文件记录测得 `events.json` 的读取从 2 次降为 1 次，`streets.json` 从 4 次降为 2 次。另验证优化版关闭加载界面时可以直接进歌。优化版开启加载后持续播放六秒并正常退出。

## Source 退歌会清理音轨缓存和未进场音符。

返回 Freeplay、故事菜单或编辑器总菜单时，Source 移除解码音轨在 Paths 和 OpenFL 中的缓存引用。直接重开歌曲和从玩法打开当前铺面编辑器时，仍可复用音轨缓存。

`PlayState` 销毁时释放未进场音符及其图像引用。核对退出后的内存时，可分别检查旧曲的音轨缓存项、音符图集的使用计数和进程内存。
