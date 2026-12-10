# Light Aim

Light Aim 是用 Godot 4.6 和 GDScript 开发的 Windows 桌面 3D 交互练习软件。公开源码包含热身、六目标、出掩体定位、水平跟枪、多目标切换，以及四种尺寸的舒尔特方块。

- **场景与交互**　用程序生成球形目标和场景几何。根据鼠标相对位移旋转第一人称相机，以射线与球体求交判断命中，并检查掩体遮挡。
- **训练与反馈**　实现准备、倒计时、训练、暂停、继续和结算。跟踪类模式按实际持续命中时间计分，支持目标血条、准星预览和短音效。
- **本地记录**　独立保存设置、各模式的最近四次成绩和历史最佳。用 Godot 的本地用户目录保存版本化 JSON。

## 运行

使用 Godot 4.6 打开 `app/project.godot`，按 **F5** 启动。在 Windows 上测试的渲染方式为 Compatibility。公开版使用独立的 `LightAimPublic` 用户数据目录。

安装 Godot 对应版本的 Windows 导出模板后，可以从编辑器的 Export 窗口选择 **Windows Desktop** 构建发布包。此仓库提供源码。

## 验证

下面的命令从仓库根目录运行。将 `godot` 替换为本机的 Godot 4.6 命令，例如 Windows 的控制台可执行文件。

```powershell
godot --headless --editor --path ./app --import
godot --headless --path ./app --script res://tests/model_test.gd
godot --headless --path ./app --script res://tests/revision_test.gd
godot --headless --path ./app -- --smoke-test
```

测试覆盖计分和历史记录、目标轨迹与帧率、掩体遮挡、鼠标输入、暂停恢复、结果页和本地保存。也可使用图形环境运行 `godot --path ./app -- --visual-test`，截图写入本地用户目录的 `visual-qa`。

Light Aim 标志由图像生成工具生成，3D 场景和目标由程序绘制，短音效由程序合成。Godot 引擎及其依赖的许可说明见 [licenses](licenses/)。
