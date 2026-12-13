# RightMouseMenu

[English](README.en.md)

RightMouseMenu 是一款适用于 macOS 15 及以上版本的 Finder 右键菜单工具。你可以通过菜单栏打开设置，管理新建文件、开发工具和实用功能等菜单项。

在项目目录中运行：

```sh
bash Scripts/run.sh
```

如需在 Xcode 中调试，请打开 `RightMouseMenu.xcodeproj`，然后运行 `RightMouseMenu` scheme。运行脚本会注册 Finder 扩展并启动应用。在 RightMouseMenu 的「权限」中打开「登录项与扩展」，启用 Finder 扩展。从旧版更新时，请启用新版扩展。如果 Finder 仍显示旧菜单，请重新启动 Finder。

在「权限」中请求 Finder 自动化权限，以使用「文件信息」。新建 Terminal 窗口和运行 iTerm2 命令时，首次使用会请求自动化权限。新建 Terminal 标签页使用系统自带的「在文件夹位置新建终端标签页」服务。Tabby 窗口和标签页通过其命令行启动器打开。

Xcode 项目文件由 `Scripts/generate_project.py` 生成。修改构建目标或资源时，请更新该脚本。

## 应用内更新

在应用菜单或菜单栏图标中选择「检查更新…」，也可在「关于」中点「立即检查」。自动检查默认开启，每 24 小时由 Sparkle 调度，可在「关于」中关闭或重新开启。新版本需要你确认下载，并在验证完成后点击「安装并重启」。

从 1.0.0 或更早版本升级时，请从 [GitHub Releases](https://github.com/w8y56f/RightMouseMenu/releases) 下载 DMG，退出旧版，把新应用拖到「应用程序」覆盖安装一次。发行包使用 ad hoc 签名，未经过 Apple 公证。Sparkle 使用内置公钥验证更新清单和 DMG。

维护者请参阅 [应用内更新发布流程](Scripts/UPDATES.md)。
