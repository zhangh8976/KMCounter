# KMCounter

一款轻巧的 Windows 键鼠使用热力图工具：实时统计、对数热度、Dark / Light 外观，以及与背景协调的四套浅色配色。

A compact Windows keyboard and mouse heatmap with logarithmic intensity, one-click date ranges, and coordinated dark/light palettes.

基于 [telppa/KMCounter](https://github.com/telppa/KMCounter) 改造，保留原项目历史，并重新设计了界面、配色与历史数据管理。

![KMCounter 4.3.0：右上角蓝牙键盘与电量状态](screenshots/v4.3.0/dark-ice.png)

## 界面与配色

先选择 **Dark / Light**，再选择模式下的配色。Dark 保留冰川青、翡翠、熔岩、琥珀；Light 提供樱粉、薄荷绿、雾蓝、淡紫，背景、统计区和键帽使用协调的同色系。

| 樱粉 · Blossom | 薄荷绿 · Mint |
| --- | --- |
| ![樱粉](screenshots/v4.3.0/light-pink.png) | ![薄荷绿](screenshots/v4.3.0/light-mint.png) |

| 雾蓝 · Mist blue | 淡紫 · Lilac |
| --- | --- |
| ![雾蓝](screenshots/v4.2.3/light-blue.png) | ![淡紫](screenshots/v4.2.3/light-lilac.png) |

设置中可以直接预览并选择外观，与托盘选项同步。两种模式分别记住上次的配色，支持中文和 English。

<p align="center">
  <img src="screenshots/v4.2.3/settings-dark-english.png" alt="Dark mode settings with palette previews" width="420">
  <img src="screenshots/v4.2.3/settings-light-blue.png" alt="Light 模式设置与完整配色预览" width="420">
</p>

主图及樱粉、薄荷绿预览更新至 4.3.0；其余配色及设置图沿用 4.2.3。图片均由程序原生窗口离屏绘制，使用合成演示数据，键盘名称和电量也是示例，不包含个人记录。

## 功能

- **蓝牙键盘状态**：色标上方显示已连接键盘名称和蓝牙上报电量，每小时读取一次；新连接立即读取。≤20% 使用柔和提示色，未上报时显示“电量未知”。多把键盘可点击状态行选择并记住偏好。
- **对数热力图**：采用 `ln(1 + count) / ln(1 + max)`，让使用次数相差几个数量级的按键仍能区分。
- **点选时间范围**：今日、本周、本月、今年、历史总计。
- **单行图标统计**：键击、左键、右键与移动距离采用简笔图标和统一小字号；数字过长时以 `k` 缩写，悬停查看精确值及鼠标细项。
- **轻量桌面界面**：32px 高统计条与功能键底边、数字键区右边缘对齐，顶部栏和底部说明向键盘收拢；保留圆角键帽和独立灰阶时间选择。
- **历史分段存储**：主文件默认保留最近 366 天，更早的每日明细按年归档；历史总计独立累计。
- **本地运行**：统计和设置保存在程序目录，关闭窗口后仍可驻留托盘。

## 开始使用

1. 从 [Releases](https://github.com/zhangh8976/KMCounter/releases) 下载对应版本的 `KMCounter-v版本-win-x64.zip` 便携包，完整解压到一个可写目录；也可以仅下载 `KMCounter.exe`。
2. 双击解压后的 exe，打开主界面并开始统计，无需另外安装 AutoHotkey。
3. 点击左上角齿轮调整设置；关闭窗口后继续在托盘运行，从托盘选择“退出”保存并结束。

数据保存在 exe 同目录的 `KMCounter.ini` 和 `history/` 中。升级时先退出旧版，再替换 exe，保留这两个位置即可延续数据。

便携包仅包含程序和使用说明，不含个人统计或配置，可以直接转发。请先解压，不要在 ZIP 内直接运行。

`--background` 仅启动托盘；`--demo` 使用合成数据展示界面，不记录输入、不写入个人统计。

## 从源码构建

运行环境：Windows，AutoHotkey **v1.1.37.02 Unicode 64-bit**。已在 Windows 10 上验证；项目使用 Windows 原生控件和 GDI+ 绘制。

在项目根目录打开 PowerShell：

```powershell
# 获取官方便携运行时与编译器，无需系统安装
.\tools\SetupRuntime.ps1

# 运行数据与界面检查
.\tools\Test.ps1

# 生成根目录的 KMCounter.exe
.\tools\Build.ps1
```

源码结构：`KMCounter.ahk` 为程序入口，`Lib/` 包含绘制、配色、存储和语言逻辑，`tests/` 包含数据及界面检查。

更多细节见 [使用与存储说明](PREVIEW.md)。

## 布局定制与联系

托盘中选择“布局定制”，会弹窗显示联系邮箱 `huizhang8080@gmail.com`，不会打开邮件应用或浏览器。

## 致谢

- 原项目与作者：[telppa/KMCounter](https://github.com/telppa/KMCounter)
- 原项目致谢：[fwt](https://www.autoahk.com/archives/35133)、[SKAN](https://www.autoahk.com/boards/viewtopic.php?f=6&t=76881)、[just me](https://github.com/AHK-just-me)、[robodesign](https://github.com/marius-sucan)
