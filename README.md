# dotfiles

使用 [GNU Stow](https://www.gnu.org/software/stow/) 管理的 linux 配置文件.

## 特性

- 📦 基于 GNU Stow 的符号链接管理
- 🛠️ Makefile 统一部署 (单包/分组/全量)
- 🔒 敏感信息通过 `.gitconfig.local` 分离
- 🚫 pre-commit hook 拦截密钥和大文件
- ✅ GitHub Actions 自动验证 stow 部署
- 📁 `.stow-local-ignore` 排除运行期文件

## 目录结构

```
.
├── Makefile              # 部署入口
├── .gitconfig            # 通用 git 配置 (别名、工具)
├── .gitconfig.local.example
├── .gitignore            # 仓库级忽略
├── .editorconfig         # 编辑器缩进规则
├── .gitattributes        # 换行规则
├── .github/workflows/    # CI
├── scripts/hooks/        # pre-commit hook
├── fcitx5/               # 输入法
├── git/                  # git 通用配置
├── hypr/                 # Hyprland
├── kitty/                # 终端
├── nvim/                 # Neovim (submodule)
├── ranger/               # 文件管理器
├── sway/                 # Sway 窗口管理器
├── swaylock/             # 锁屏
├── tmux/                 # tmux
├── waybar/               # 状态栏
└── zsh/                  # zsh
```

Gnu Stow 使用两个文件夹来管理两个文件树之间的映射，分别是：

- `stow dir`：默认为当前文件夹
- `target dir`：默认为当前文件夹的父文件夹

`stow dir`下每一个顶层的子文件夹都是一个单独的文件树,
`target dir`下是多个这样的文件树在同一起始路径的层叠展开，后者的文件树使用**符号链接**指向前者的文件树。

## 第一次收集配置文件

第一次收集配置文件时，推荐使用`--adopt`选项转移配置文件。具体操作如下：

1. 在家目录下创建`stow dir`， 比如命名为 dotfiles。

2. 在`stow dir`下分门别类的创建好各类配置文件的文件夹，比如专门放置 bash 相关配置文件的文件夹。

3. 在 bash 文件夹下创建对应的配置文件，文件内容为空即可，比如`.bashrc`，`.bash_profile`。

4. 在`stow dir`下执行`stow --adopt bash`，这一命令分别对比`target dir`（也即是家目录）和 bash 目录的结构，
   并将家目录下同树结构的文件采纳到`stow dir`下：将`.bashrc`移到bash目录覆盖掉对应的空配置文件，
   并在家目录创建符号链接指向转移过来的配置文件。

5. 重复上述 2-4 步，陆续添加其他文件夹和配置文件。

收集到配置文件后，我们一般使用 git 来管理，这样可以方便的跟踪修改，也可以方便的拉取到另一台电脑上。
实际上，我们上面使用的`--adopt` 命令可以结合 git 来方便的对比两台电脑间配置文件的不同。
`--adopt`选项会处理 stow 遇到的冲突文件，并统一采用`target dir`下的文件**替换**`stow dir` 下的文件，
当`stow dir`被 git 管理时，被替换的文件就可以方便的和仓库中的文件对比，方面你修改，采纳，或者删除。

**注意**: `--adopt`选项会修改`stow dir`下的内容，非第一次收集配置文件，或者`stow dir`没有被版本控制软件管理前，请谨慎使用。

## 将收集的配置文件应用到新的系统中

本项目使用 `Makefile` 统一管理 stow 部署，常用命令：

```sh
make              # 部署所有包 (stow + hooks)
make PKG=zsh      # 只部署单个包
make stow-gui     # 只部署 GUI 组 (sway, waybar, kitty, ...)
make stow-cli     # 只部署 CLI 组 (zsh, tmux, ranger, nvim)
make stow-im      # 只部署输入法 (fcitx5)
make stow-tool    # 只部署开发工具 (git)
make check        # 检查冲突
make verify       # 验证符号链接
make adopt        # 采纳本地文件覆盖仓库
make restow       # 重新链接
make unstow       # 移除所有链接
make pkglist      # 导出系统已安装包
make deps         # 从 pkglist.txt 安装软件
make help         # 查看完整帮助
```

首次在新机器部署：

```sh
git clone <repo> ~/dotfiles
cd ~/dotfiles
make install      # 等价于 submodule + hooks + stow
```

如需手动调用 stow，等价命令是：
```sh
stow -d . -t $HOME -S bash
```

也可以使用多个组合命令：`stow -S pkg1 pkg2 -D pkg3 pkg4 -S pkg5 -R pkg6`

- `-d` 指定 stow 文件夹
- `-t` 指定 target 文件夹
- `-D` 移除已创建的文件树
- `-S` 创建指定的文件树
- `-R` 移除并重新创建指定的文件树

- `--ignore=regexp` 忽略`stow dir`下指定匹配模式的文件
- `--defer=regexp` 跳过`target dir`下指定匹配模式的文件
- `--override=regexp` 强制替换`target dir`下指定匹配模式的文件

- `--no-folding` stow 默认创建最少的符号链接。这一选项会使 stow 逐一创建每一个文件的符号链接，而不是创建一整个文件夹的链接。
- `--dotfiles` 在 stow dir 下的文件名如果有`dot-`前缀，在创建链接时，链接名字会替换为以`.`为前缀，
  比如：`～/.zshrc -> dotfiles/zsh/dot-zshrc`

GNU Stow 不会对冲突的文件做任何处理，并中断所有操作，我没有找到一个快捷的覆盖已存在文件的选项，
`-D` 和 `--override=regexp` 并不能对已存在的文件进行覆盖替换，除非它是符号链接或者文件夹并已经处于`stow dir`的管理之下。

如果因为文件已经存在而发生了冲突，一个直接的办法是先删掉已存在的文件。而另一个方法则是结合使用 `--adopt`选项和 git。
首先将已存在的配置文件全部采纳到 git 管理之下的 stow dir，然后选择性的采纳，修改，或舍弃，
使用 git 的 commit 和 checkout，你可以方便的取舍冲突的配置文件。
如果你知道stow更好的方法，请在 issue 中告诉我，谢谢～

更多信息请参见 [GNU Stow 手册页](https://www.gnu.org/software/stow/manual/stow.html)

## 软件包备份和恢复

```sh
# 获取当前系统中主动安装的包
pacman -Qqet > pkglist.txt
# 从列表文件安装软件包
pacman -S --needed - < pkglist.txt
# 如果其中包含AUR等外部包，需要过滤后再执行
pacman -S --needed $(comm -12 <(pacman -Slq | sort) <(sort pkglist.txt))
# 移除没有列在文件中的包
pacman -Rsu $(comm -23 <(pacman -Qq | sort) <(sort pkglist.txt))
```

更多信息请参见 [pacman archlinux wiki](https://wiki.archlinux.org/index.php/Pacman/Tips_and_tricks#Install_packages_from_a_list)

## 工具配置及其依赖

### Z Shell (ZSH)

配置文件: `zsh/.zshrc`

依赖:

- **oh-my-zsh** - ZSH 框架
- **zsh-syntax-highlighting** - ZSH 语法高亮插件
- **zsh-autosuggestions** - ZSH 自动建议插件
- **z plugin** - ZSH 目录跳转插件
- **fzf-zsh-plugin** - ZSH 模糊查找插件
- **fcitx5** - 输入法框架

### Tmux

配置文件: `tmux/.tmux.conf`

依赖:

- **tmux** - 终端复用器
- **tmux plugin manager (tpm)** - Tmux 插件管理器
- **tmux-resurrect** - Tmux 环境保存/恢复插件
- **tmux-continuum** - Tmux 自动连续保存插件
- **xsel 或 xclip** - 系统剪贴板访问工具
- **perl** - 脚本处理工具
- **sed** - 文本流处理器
- **awk** - 文本处理语言

### Neovim

配置文件: `nvim/.config/nvim/`

依赖:

- **neovim** - Vim 文本编辑器的现代化版本

### Kitty Terminal

配置文件: `kitty/.config/kitty/`

依赖:

- **kitty** - GPU 加速终端模拟器
- **JetBrains Mono Nerd Font** - 包含开发者图标的编程字体

### Ranger File Manager

配置文件: `ranger/.config/ranger/`

依赖:

- **ranger** - 终端文件管理器
- **imagemagick** - 图像预览所需工具 (通过 scope.sh 脚本)
- **各种系统工具** - 如 less, cat 等用于文件预览

### Fcitx5 Input Method

配置文件: `fcitx5/.config/fcitx5/`

依赖:

- **fcitx5** - 输入法框架

### Sway Window Manager

配置文件: `sway/.config/sway/config`

依赖:

- **sway** - Wayland 窗口管理器
- **waybar** - 状态栏
- **swayidle** - 电源管理工具
- **swaylock** - 屏幕锁定工具
- **wmenu-run** - 应用程序启动器
- **wlogout** - 登出对话框
- **flameshot** - 屏幕截图工具
- **wireplumber/wpctl** - 管道服务器音频控制工具
- **brightnessctl** - 亮度控制工具
- **grim** - 屏幕截图工具
- **pactl** - PulseAudio 控制工具
- **dbus-update-activation-environment** - DBus 环境更新工具
- **gnome-keyring-daemon** - GNOME 密钥环守护进程
- **wl-paste** - Wayland 剪贴板工具
- **cliphist** - 剪贴板历史管理器
- **nm-applet** - 网络管理小程序
- **polkit-gnome-authentication-agent-1** - 授权认证代理
- **systemctl** - systemd 系统管理工具

### Waybar Status Bar

配置文件: `waybar/.config/waybar/`

依赖:

- **waybar** - 模块化状态栏
- **JetBrainsMono Nerd Font** - 包含图标的编程字体
- **fontawesome** - 字体图标集
- **python** - Python 解释器 (用于自定义媒体播放器脚本)
- **mpris 支持的媒体播放器** - 如 Spotify、VLC 等 (用于媒体模块)

### Git

配置文件: `git/.gitconfig`

依赖:

- **git** - 分布式版本控制系统
- **meld** - 图形化差异比较和合并工具
- **delta** - 语法高亮 diff 分页器（由 `core.pager = delta` 调用；**未安装时所有走 pager 的 git 命令会报错** `cannot run delta`，需先安装：`sudo pacman -S delta`）
- **gh** - GitHub CLI（仅用于 `credential helper` 提供 GitHub 凭据，可选）
- **git-lfs** - 仅当使用 LFS 仓库时需要；全局配置中 `filter.lfs` 段为 `required = false`，未安装也不报错（`pacman -S git-lfs`）
- **ghproxy.com** - GitHub 访问加速服务 (配置中使用)
