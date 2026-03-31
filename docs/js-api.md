# JS Runtime API

本文定义 Pivot 当前支持的 JavaScript runtime 接口约定，包括行为、错误处理和推荐用法。

## 1. 命名空间

runtime 会注入一个全局对象：

```javascript
launcher
```

当前支持的命名空间：

- `launcher.hotkey`
- `launcher.window`
- `launcher.screen`
- `launcher.runtime`
- `launcher.system`

## 2. 设计原则

- JS API 采用 Hammerspoon 风格对象模型，暴露 `window` 和 `screen` 对象。
- 参数错误和运行时失败都通过 JavaScript `throw` 返回给调用方。
- JS 可以用 `try/catch` 静默处理错误，也可以用 `launcher.runtime.onError(...)` 做统一通知。
- 不支持的窗口操作必须直接报错，不应修改窗口位置、大小，也不应留下额外状态。
- Runtime 窗口中的日志文本框会展示最近的 `console.log(...)` 输出，以及 API 错误和 fatal error。

## 3. `launcher.hotkey`

### `launcher.hotkey.register(descriptor, callback)`

注册一个全局快捷键。

```javascript
launcher.hotkey.register("option+shift+left", function () {
  const win = launcher.window.focusedWindow();
  if (win) {
    win.moveOneScreenWest();
  }
});
```

规则：

- `descriptor` 为字符串，格式是 `modifier+modifier+key`。
- 当前支持的修饰键：`cmd` / `command`、`ctrl` / `control`、`alt` / `option`、`shift`。
- 当前支持的主键：`a-z`、`0-9`、`space`。
- `callback` 必须是函数。
- 返回值为 `true` 表示注册成功，`false` 表示注册失败。
- 失败时同时会抛出 JS 异常，因此调用方应把返回值当作补充信息，不应依赖 `false` 做正常分支控制。

失败场景：

- 热键描述为空或格式不合法。
- 热键键位不受支持。
- callback 不是函数。
- 热键注册失败，例如与现有热键冲突。

## 4. `launcher.window`

### `launcher.window.focusedWindow()`

返回当前聚焦窗口对象；如果当前没有可操作的聚焦窗口，返回 `null` 或抛错。

### `launcher.window.frontmostWindow()`

返回当前最前面的窗口对象。当前实现与 `focusedWindow()` 等价。

### `window.id()`

返回窗口标识符。

### `window.frame()`

返回窗口绝对坐标：`{ x, y, w, h }`。

### `window.screen()`

返回当前窗口所在的 `screen` 对象。

### `window.maximize()`

将窗口调整到当前显示器的可见区域。

### `window.restore()`

恢复最近一次由 runtime 记录的窗口尺寸和位置。

### `window.toggleMaximize()`

在最大化和恢复之间切换。

### `window.setFrame(rect)`

直接设置窗口绝对坐标。

### `window.setFrameInScreenBounds(rect)`

设置窗口坐标，并确保结果被限制在目标屏幕可见区域内。

### `window.moveToScreen(screen)`

将窗口移动到指定显示器，保持相对位置和大小。

### `window.moveOneScreenWest()` / `window.moveOneScreenEast()` / `window.moveOneScreenNorth()` / `window.moveOneScreenSouth()`

将窗口移动到相邻显示器。

### `window.moveToUnit(unitRect)`

按照当前屏幕可见区域上的单位矩形移动并缩放窗口。`unitRect` 格式也是 `{ x, y, w, h }`，范围通常在 `0...1`。

## 5. `launcher.screen`

### `launcher.screen.mainScreen()`

返回主屏幕对象。

### `launcher.screen.allScreens()`

返回所有屏幕对象数组。

### `screen.id()` / `screen.name()`

返回屏幕标识和名称。

### `screen.frame()` / `screen.fullFrame()`

分别返回可见区域和完整区域的绝对坐标。

### `screen.toWest()` / `screen.toEast()` / `screen.toNorth()` / `screen.toSouth()`

返回相邻屏幕对象，不存在时返回 `null`。

### `screen.toUnitRect(rect)` / `screen.fromUnitRect(unitRect)`

在绝对坐标和单位矩形之间转换。

行为约束：

- 如果当前没有聚焦窗口、无辅助功能权限、目标显示器不存在，或应用不支持 move/resize，都必须报错。
- 遇到 `unsupported operation` 时，runtime 只返回错误，不应改变窗口位置、大小，也不应污染 restore 状态。

## 6. `launcher.runtime`

### `launcher.runtime.onError(handler)`

注册统一错误通知回调。

```javascript
launcher.runtime.onError(function (error) {
  console.log(error.code, error.operation, error.message);
});
```

说明：

- `handler` 传入 `null` 或 `undefined` 时会清除当前 handler。
- 该 handler 会在 runtime API 即将向 JS 抛错前收到通知。
- handler 收到通知后，原始调用仍然会继续抛出异常；如果想静默处理，请在调用点使用 `try/catch`。

错误对象字段：

- `message`: 面向用户的错误说明。
- `code`: 稳定的错误码。
- `operation`: 失败的 API 名称，例如 `window.maximize`。

当前常见错误码：

- `invalid_argument`
- `accessibility_permission_denied`
- `focused_application_unavailable`
- `focused_window_unavailable`
- `focused_window_missing_frame`
- `focused_window_not_on_known_screen`
- `no_screen_in_direction`
- `unsupported_operation`
- `no_stored_restore_frame`
- `runtime_error`

## 7. `launcher.system`

### `launcher.system.playAlertSound()`

播放系统警告音。

```javascript
launcher.runtime.onError(function (error) {
  if (error.code === "unsupported_operation") {
    launcher.system.playAlertSound();
  }
});
```

用途：

- 对 runtime API 失败做可听通知。
- 与 `try/catch` 结合时，可以做到“统一提示 + 局部静默”。

## 8. 错误处理建议

### 7.1 局部静默

```javascript
try {
  const win = launcher.window.focusedWindow();
  if (win) {
    win.maximize();
  }
} catch (error) {
  // 静默处理
}
```

### 7.2 统一播警告音

```javascript
launcher.runtime.onError(function (error) {
  launcher.system.playAlertSound();
});
```

### 7.3 仅对部分错误播音

```javascript
launcher.runtime.onError(function (error) {
  if (error.code === "unsupported_operation") {
    launcher.system.playAlertSound();
  }
});

try {
  const win = launcher.window.focusedWindow();
  if (win) {
    win.toggleMaximize();
  }
} catch (error) {
  // 调用方决定是否继续忽略
}
```

## 9. 日志规则

- `console.log(...)` 会进入 Runtime 窗口中的最近日志文本框。
- runtime API 错误会以 `[error] ...` 形式写入最近日志。
- 未捕获的 fatal error 会以 `[fatal] ...` 形式写入最近日志，并让 runtime 进入失败状态。

## 10. 示例

- JS 示例：`examples/runtime-example.js`
- JSON 快捷键样例：`examples/runtime-move-window-hotkeys.json`
