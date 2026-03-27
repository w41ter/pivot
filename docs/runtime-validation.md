# Runtime Validation

最小示例脚本见 `examples/runtime-example.js`。

手工验证步骤：

1. 在 Runtime 窗口启用 runtime，并将脚本路径指向 `examples/runtime-example.js`。
2. 确认 Runtime 状态变为 Running，且已注册热键列表里出现 `Option+Shift+H` 和 `Option+Shift+M`。
3. 打开一个支持移动和缩放的普通窗口，按 `Option+Shift+H`，确认窗口移动到左侧显示器；如果当前没有左侧显示器，应保持原状。
4. 按 `Option+Shift+M` 一次，确认窗口切换到当前显示器的可见区域最大化；再次按下，确认窗口恢复到原始尺寸和位置。
5. 修改脚本后点击 Reload；如果开启了 Auto Reload，修改脚本路径或日志转发设置后应看到 runtime 自动 reload 或停止到 Stopped 状态。

已知限制：

- 需要先授予 `Window Switcher` Accessibility 权限，否则 runtime 热键触发窗口操作时会失败。
- 部分应用、系统窗口或受限窗口不支持通过 Accessibility 移动或 resize，Runtime 可能显示失败信息。
- 跨显示器移动依赖当前显示器拓扑；当目标方向没有相邻显示器时，不会发生移动。
