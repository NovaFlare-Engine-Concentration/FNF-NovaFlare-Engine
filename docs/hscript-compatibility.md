# Source 侧 HScript 兼容性

Source 侧使用 `hscript-iris-improved` 在游戏运行时解析和执行模组脚本。以下对照使用项目锁定的 HII 修订 `da1534b8`、本仓库的限定类名补丁和编译期 Haxe 4.3.7。

## Lua 片段可以使用现有的完整类路径。

```lua
runHaxeCode([[
    var rgb = new shaders.RGBPalette();
    game.getLuaObject('hold0').shader = rgb.shader;
    setVar('rgb', rgb);
]])
```

`shaders.RGBPalette` 是 NovaFlare 为旧模组注册的路径，对应当前的 `general.shaders.RGBPalette`。兼容处理保留源码自带的 `var` 和类型注解。对于独立的旧式裸构造赋值，`setHaxeSyntaxFix(true)` 只补 `var`。Lua 错误位置会扣除这次添加的字符，再定位到原始片段。 [旧路径注册](../source/scripts/init/InitScriptData.hx#L110) · [Lua 执行入口](../source/scripts/hscript/HScriptBase.hx)

直接取 `shaders.RGBPalette` 类值和调用 `haxe.Timer.stamp()` 一类的限定静态方法时，解释器先按普通表达式解析前缀。首段缺少变量时，才按完整路径查找已注册的类或枚举。当前作用域的同名变量仍有优先级，原有禁止导入的类型不能通过此路径解析。 [HII 依赖补丁](../tools/hscript-iris-qualified-type-paths.patch)

### 本地构建会应用 HII 补丁。

安装 haxelib 依赖后，在仓库根目录运行 `pwsh -File tools/setup-novaflare-render-dependencies.ps1 -Component ImageCoordinates`，再执行对应平台的 Lime 构建。现有 CI 的依赖准备步骤也会应用该补丁。

## 编译期检查与 HII 的运行结果存在差异。

| 场景 | 编译期 Haxe | 当前 HII 实测 |
| --- | --- | --- |
| 变量、参数和返回类型 | `var n:Int = "text"` 在类型检查时报错 | 同一表达式可以执行，函数参数、返回值和 `Array<Int>` 的元素也可出现不符合标注的值 |
| 默认参数 | `function read(n:Int = 4) return n;` 可省略参数，结果为 `4` | 同一写法省略参数会报缺参，`function read(?n:Int = 4)` 省略参数得到 `null` |
| 类型转换与异常 | `cast(value, Int)` 在运行时检查转换，`catch(e:Int)` 按类型匹配异常 | 夹具中的安全转换返回了原字符串，`catch(e:Int)` 也截获了字符串 |
| 接口和泛型 | 编译器检查接口要求的方法，并支持泛型函数 | 声明 `implements` 的脚本类可以缺少接口方法，运行时类型判断也不会将该对象视作此接口。泛型类的语法可解析，泛型函数的 `<T>` 在夹具中解析失败 |
| 模块子类型 | `sample.PaletteModule.AdditionalPalette` 是源码有效类型路径 | 直接按该路径构造会查找失败，夹具里的 `import sample.PaletteModule.AdditionalPalette` 后用 `new AdditionalPalette()` 可执行 |

[Haxe 模块子类型](https://haxe.org/manual/type-system-module-sub-types.html) · [默认参数](https://haxe.org/manual/types-function-default-values.html) · [安全转换](https://haxe.org/manual/expression-cast-safe.html)

HII 的解析器也未通过针对 `abstract`、`enum abstract`、`interface` 声明和 `macro` 的最小样例。这些构造在 Haxe 源码里需要编译器的类型、转换或宏阶段。运行时类型查找只能找到已经进入游戏构建或由脚本加载器注册的类型。 [Haxe 死代码消除](https://haxe.org/manual/cr-dce.html)

## 脚本类继承跨过宿主边界时会出现差异。

以下例子使用测试夹具里的普通原生父类 `NativeParent`。父类的 `virtualScore()` 内部调用 `score()`。

```haxe
class Child extends NativeParent {
    public function new() super();
    override public function score():Int return 9;
}
```

编译期子类的 `child.score()` 和 `child.virtualScore()` 都返回 `9`。打开脚本类声明的 HII 夹具分别返回 `9` 和父类的 `4`。把脚本子类传给接受并返回 `NativeParent` 的原生方法，也能复现返回对象丢失脚本新增字段。普通父类的包装对象、带引擎代理的 `IScriptedClass` 和纯脚本父类各有独立的构造路径。 [Haxe 继承](https://haxe.org/manual/types-class-inheritance.html)

脚本类继承另一个脚本类的夹具发生了空字段错误。通过 `import` 后用短名继承已注册的宿主类，在对照中可以工作。完整旧路径写在 `extends` 中会走不同的父类查找，仍能复现相同错误。两份独立解释器登记同一全名的脚本类时，第二份复用了第一份定义。模组中跨脚本使用的类应有明确、互不冲突的包名。

## 脚本入口的配置会影响可用语法。

| 入口 | 当前代码设置 |
| --- | --- |
| Source 侧普通 `.hx` 文件 | 启用类型、元数据、字符串插值与 JSON 解析 |
| Lua 的 `runHaxeCode` | 使用独立的片段入口，每次调用解析字符串，只显式开启类型 |
| 预加载脚本扫描 | 只提取资源引用，启用类型、元数据与 JSON 解析 |
| Source 侧 `.hxc` 和 `.hxs` | 通过单独的脚本类模块加载器注册类 |

普通 Source 侧 `.hx` 和 `runHaxeCode` 的解释器默认未开启脚本类与枚举声明。共享解析器在反复解析带包声明的文本时，夹具还复现了包名和请求包约束的残留。脚本类模块加载器为每个文件创建解析器。Codename 端使用 `hscript-improved` 与独立导入流程，Iris 的旧路径映射注册在 Source 侧。 [文件脚本](../source/scripts/hscript/HScript.hx) · [Lua 片段](../source/scripts/hscript/HScriptBase.hx) · [预加载扫描](../source/states/loadingState/backend/DataPreload.hx)

高频回调里的 `runHaxeCode` 会重复解析源码，调用内的 `new` 也会重复构造对象。这两项开销可分别测量。当前局部对照只验证解析和执行行为，Android 帧时间需要在设备上采样。
