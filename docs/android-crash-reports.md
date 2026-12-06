# Android 崩溃报告记录源码位置。

Android 崩溃日志位于游戏目录的 `crash/native-crash-*.txt`。日志里有 Haxe 调用栈时，先查看其中的源码文件和行号。原生信号中的 `pc` 和 `frame_N` 记录 CPU 执行位置，可用同次构建的符号文件查到 C++ 源码位置。

原生崩溃弹窗使用 AndroidTool 的粉蓝渐变样式。详情可以滚动，也可以长按选中文本并复制日志路径。

## 用同次构建的符号文件查询原生源码位置。

从生成 APK 的同一次 GitHub Actions 运行下载 `androidNativeSymbols`，保留解压后的 ABI 目录。此构建产物来自 Gradle 剥离调试信息前的 `libApplicationMain.so`。本地发布构建可以直接使用 `export/release/android/bin/app/build/intermediates/merged_native_libs/release/mergeReleaseNativeLibs/out/lib/`。

在仓库根目录运行下面的命令。`-NdkBin` 指向 Android NDK 的 `toolchains/llvm/prebuilt/<host>/bin`。设置了 `ANDROID_NDK_ROOT`、`ANDROID_NDK_HOME` 或 `ANDROID_NDK` 时，脚本会尝试从该目录找到工具。

```powershell
pwsh -File tools/symbolicate-native-crash.ps1 `
  -RootDir ./crash-reports `
  -SymbolsDir ./androidNativeSymbols `
  -NdkBin /path/to/ndk/toolchains/llvm/prebuilt/<host>/bin
```

脚本以日志中的 GNU Build ID 核对 ELF 构建，输出写到 `-RootDir` 下的 `symbolicated_reports/`。文本显示已定位的文件、行号、列号和函数。CSV 另含原始地址供调查使用。旧版日志缺少 Build ID，只有已确认符号文件和 APK 来自同次构建时才使用 `-AssumeSameBuild`。

系统库和外部原生库的报错需要各自对应的符号文件。调用栈损坏、执行位置缺失或符号中没有行号的帧，会在报告中标记定位状态。
