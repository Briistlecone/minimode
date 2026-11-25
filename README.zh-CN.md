<p align="center"><img src="assets/icon-on.png" width="128" alt="MiniMode 图标"></p>

<h1 align="center">MiniMode</h1>
<p align="center"><b>点一下，MacBook 变成家里的常开服务器；再点一下，变回笔记本。</b></p>
<p align="center"><a href="README.md">English</a></p>

---

家里放着一台 MacBook？MiniMode 把它变成一台小 Mac mini：插着电、合上盖、屏幕熄灭，照样跑你的服务、下载、AI agent 和远程会话。

要带走的时候，点一下（或者直接拔掉电源），它就恢复成正常会睡眠的笔记本。

## 它做什么

| | MiniMode **关**（笔记本） | MiniMode **开**（家用服务器） |
|---|---|---|
| 合上盖子 | 睡眠 | 继续运行，**屏幕自动熄灭** |
| 插着电源 | 空闲就睡 | 永不睡眠，硬盘不休眠，可网络唤醒 |
| 拔掉电源 | — | **自动关闭服务器模式**（可选） |
| 菜单栏 | <img src="docs/icon-off.png" height="16"> 划掉的 Mac mini | <img src="docs/icon-on.png" height="16"> Mac mini |

- **单击**菜单栏图标切换，**双指点按**看状态和选项。
- **设置会还原**：开启前先记下你原来的充电睡眠设置，关闭时原样恢复。
- **钩子（hooks）**：`~/.config/minimode/on.d/` 和 `off.d/` 里的脚本会在切换时运行，可以顺带启动 / 停止你自己的服务、隧道或 agent。
- **命令行**：`minimode on | off | toggle | status`，和 app 用同一套逻辑。
- 原生 Swift 小程序，无依赖，支持 Apple Silicon 和 Intel，macOS 13+。

## 安装

**下载安装**：在 [Releases](../../releases) 下载 `MiniMode-x.y.z.zip`，解压后把 `MiniMode.app` 拖进「应用程序」。
目前还没有公证，第一次打开请**右键 → 打开**（或到 系统设置 → 隐私与安全性 → *仍要打开*）。

**从源码安装**（需要 Xcode 命令行工具）：

```bash
git clone https://github.com/Briistlecone/minimode.git && cd minimode && ./scripts/install.sh
```

第一次打开时会请你输入一次密码，用来添加权限规则（见[安全说明](#安全说明)）。之后切换不再需要密码。

## 当服务器用

MiniMode 负责让 Mac 不睡；怎么从外面连进来由你决定。常见搭配：

- **远程访问**：系统设置 → 通用 → 共享 → 打开**远程登录**（SSH）和 / 或**屏幕共享**。配合 [Tailscale](https://tailscale.com) 可以在任何地方连回家。
- **只在服务器模式下运行某些东西**：把脚本放进 `~/.config/minimode/on.d/`（再在 `off.d/` 放一个对应的停止脚本），参考 [`examples/hooks`](examples/hooks)。
- **电池健康**：长期插电的话，在 系统设置 → 电池 里打开 80% 充电上限。
- **散热**：MacBook Air 没有风扇，放在通风的地方，别压在枕头底下。

## 原理

MiniMode 只是对苹果自带 `pmset` 的一层薄封装：

```
开： pmset -a disablesleep 1
     pmset -c sleep 0 disksleep 0 displaysleep 2 womp 1 powernap 0
关： pmset -a disablesleep 0
     pmset -c <你之前保存的设置>
```

开启 `disablesleep` 后，合盖时内建屏幕不会自己熄灭，所以 app 会监听合盖状态并主动关屏（`pmset displaysleepnow`）。电池模式的设置从不改动。

全部代码就是 [`cli/minimode`](cli/minimode)（约 100 行 zsh）加 [`App/main.swift`](App/main.swift)。

## 安全说明

修改睡眠设置需要管理员权限。MiniMode 不装常驻的 root 后台程序，而是在 `/etc/sudoers.d/minimode` 加一行：

```
<你的用户名> ALL=(root) NOPASSWD: /usr/bin/pmset
```

它只允许你的账户免密码运行 `pmset`（电源设置）这一个命令，不能用 root 跑别的。随时可以移除：

```bash
minimode unsetup
```

## 卸载

```bash
minimode off; minimode unsetup
rm -rf ~/Applications/MiniMode.app ~/.local/bin/minimode ~/Library/Application\ Support/MiniMode ~/.config/minimode
```

## 类似项目

合盖不睡并不是新点子，[Amphetamine](https://apps.apple.com/app/amphetamine/id937984704)、[Sleepless](https://github.com/Aboudjem/Sleepless)、[LidAwake](https://github.com/TurboKach/LidAwake) 等都能做到。MiniMode 刻意只做一件事：给「有时放家里、有时带出门」的 MacBook 一个开 / 关的**服务器模式**，带走时把你自己的设置还回去。

## 许可证

MIT
