# 🍓 草莓计时（免 Xcode 版）

只需要 Apple「命令行工具」（装过 Homebrew 的 Mac 一般已经有了），不用装 Xcode。需要 macOS 14 或更新。

## 编译并安装

```bash
cd ~/Downloads/StrawberryTimer
bash build.sh install
```
会编译、拷进「应用程序」并自动打开。只想试运行、不安装：`bash build.sh`

## 使用

- **主窗口**：计时 / 统计（日·周·月图表）/ 记录（补录）/ 标签（主标签 + 子标签）
- **菜单栏**：草莓 + 计时时长。左键点 = 停止；右键 = 菜单（开始标签、桌面小窗、小窗置顶、开机自启、退出）
- **桌面小窗**：贴在桌面上，显示当前计时、停止按钮、标签快捷开始。按住空白处可拖动；鼠标移上去右上角有 × 可隐藏；右键菜单栏草莓可重新显示或设为置顶
- 关闭主窗口后 App 仍在菜单栏运行

数据保存在 `~/Library/Application Support/StrawberryTimer/data.json`。

## 修改后重新编译

改完 `Sources/` 里的代码，再运行一次 `bash build.sh install` 即可。
