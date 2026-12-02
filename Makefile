STOW_DIR  := $(shell dirname $(realpath $(lastword $(MAKEFILE_LIST))))
TARGET    := $(HOME)
PACKAGES  := $(filter-out scripts,$(patsubst %/,%,$(patsubst $(STOW_DIR)/%,%,$(wildcard $(STOW_DIR)/*/))))
SHELL     := /bin/bash

# 包分组
GUI_PKGS  := sway swaylock waybar kitty hypr
CLI_PKGS  := zsh tmux ranger nvim
IM_PKGS   := fcitx5
TOOL_PKGS := git
AI_PKGS   := ai

.PHONY: help guard stow unstow restow restow-fresh adopt check verify list pkglist backup deps clean purge hooks install all waybar-restart
.PHONY: stow-gui stow-cli stow-im stow-tool stow-ai xdg-backup xdg-restore ai-init skills

## 默认: 安装所有
all: hooks stow

## 显示帮助
help:
	@echo "用法: make [target] [PKG=<包名>]"
	@echo ""
	@echo "部署 (单包):"
	@echo "  stow       创建符号链接"
	@echo "  unstow     移除符号链接"
	@echo "  restow     重新创建符号链接"
	@echo "  adopt      用本地文件覆盖仓库配置"
	@echo ""
	@echo "部署 (按组):"
	@echo "  stow-gui   部署 GUI 应用 $(GUI_PKGS)"
	@echo "  stow-cli   部署 CLI 工具 $(CLI_PKGS)"
	@echo "  stow-im    部署输入法   $(IM_PKGS)"
	@echo "  stow-tool  部署开发工具 $(TOOL_PKGS)"
	@echo "  stow-ai    部署 AI 工具 $(AI_PKGS)"
	@echo ""
	@echo "维护:"
	@echo "  guard      检查受保护根文件完整性 (.stow-local-ignore)"
	@echo "  waybar-restart  重启 waybar (日志 ~/.local/state/waybar.log)"
	@echo "  check      检查冲突文件"
	@echo "  verify     验证符号链接完整性"
	@echo "  list       列出所有可管理的包"
	@echo "  update     拉取 submodule 更新"
	@echo "  submodule  初始化并更新 submodule"
	@echo "  pkglist    导出当前系统安装的包列表"
	@echo "  deps       从 pkglist.txt 安装软件"
	@echo "  clean      清理临时文件"
	@echo "  purge      删除包列表备份"
	@echo "  hooks      安装 git hooks"
	@echo "  install    完整安装 (submodule + stow + hooks)"
	@echo "  xdg-backup  备份 XDG 状态/历史到当前目录"
	@echo "  xdg-restore 从当前目录恢复 XDG 状态/历史"
	@echo "  ai-init     初始化 AI 工具配置"
	@echo "  skills      安装 AI skills"
	@echo "  restow-fresh  强制重建为符号链接"

## 重启 waybar (日志截断重写到 ~/.local/state/waybar.log)
waybar-restart:
	@pkill -x waybar; sleep 1; \
	mkdir -p $(HOME)/.local/state; \
	: > $(HOME)/.local/state/waybar.log; \
	setsid nohup waybar -c $(HOME)/.config/waybar/config.jsonc -s $(HOME)/.config/waybar/style.css >> $(HOME)/.local/state/waybar.log 2>&1 & \
	sleep 1; \
	if pgrep -x waybar >/dev/null; then \
		echo "[+] waybar 已重启"; \
	else \
		echo "[-] waybar 启动失败, 查看 ~/.local/state/waybar.log"; \
		exit 1; \
	fi

## 列出所有包
list:
	@echo "GUI:  $(GUI_PKGS)"
	@echo "CLI:  $(CLI_PKGS)"
	@echo "IM:   $(IM_PKGS)"
	@echo "TOOL: $(TOOL_PKGS)"
	@echo "AI:   $(AI_PKGS)"

## 初始化 submodule (nvim)
submodule:
	@if [ -f .gitmodules ]; then git submodule update --init --recursive; fi

## 更新 submodule
update: submodule
	@if [ -f .gitmodules ]; then git submodule update --remote --recursive; fi

## 共用 stow 函数: 对一组包执行 stow
# 用法: $(call stow-group,目标名,包列表)
define stow-group
	@for p in $(2); do \
		if [ -d "$(STOW_DIR)/$$p" ]; then \
			echo "  ==> $(1): $$p"; \
			stow --dotfiles -d $(STOW_DIR) -t $(TARGET) -S $$p 2>/dev/null || echo "    (跳过,可能已链接)"; \
		fi; \
	done
endef

## 创建符号链接
stow:
	@if [ -n "$(PKG)" ]; then \
		echo "  ==> stow: $(PKG)"; \
		stow --dotfiles -d $(STOW_DIR) -t $(TARGET) -S $(PKG) 2>/dev/null || echo "    (跳过,可能已链接)"; \
	else \
		for p in $(PACKAGES); do \
			echo "  ==> stow: $$p"; \
			stow --dotfiles -d $(STOW_DIR) -t $(TARGET) -S $$p 2>/dev/null || echo "    (跳过,可能已链接)"; \
		done; \
	fi

## 按组部署
stow-gui:
	$(call stow-group,stow-gui,$(GUI_PKGS))

stow-cli:
	$(call stow-group,stow-cli,$(CLI_PKGS))

stow-im:
	$(call stow-group,stow-im,$(IM_PKGS))

stow-tool:
	$(call stow-group,stow-tool,$(TOOL_PKGS))

## ai 用 --no-folding: 逐文件链接, 避免把 ~/.config/opencode 等运行期目录折叠成目录链接而隐藏工具运行期数据
stow-ai:
	@stow --dotfiles --no-folding -d $(STOW_DIR) -t $(TARGET) -S ai 2>/dev/null || echo "  (跳过,可能已链接)";

## 移除符号链接
unstow:
	@for p in $(PACKAGES); do \
		stow -d $(STOW_DIR) -t $(TARGET) -D $$p || echo "  未链接: $$p"; \
	done

## 重新链接
restow: unstow stow

## 强制重建 (删除目标真实文件后重建)
restow-fresh:
	@tmp=$$(mktemp); \
	for p in $(PACKAGES); do \
		if [ ! -d "$$p" ]; then continue; fi; \
		(cd $$p && find . -type f -not -name ".stow-local-ignore") > $$tmp; \
		while IFS= read -r f; do \
			[ "$$f" = "./.gitignore" ] && continue; \
			case "$$f" in \
				*/dot-*) f=$$(echo "$$f" | sed 's|/dot-|/.|g') ;; \
			esac; \
			target="$(TARGET)/$${f#./}"; \
			if [ -e "$$target" ] && [ ! -L "$$target" ]; then \
				echo "  移除真实文件: $$target"; \
				rm -f "$$target"; \
			fi; \
		done < $$tmp; \
	done; \
	rm -f $$tmp
	$(MAKE) stow

## 用本地文件覆盖仓库配置 (首次收集或迁移时使用)
adopt:
	@for p in $(PACKAGES); do \
		stow --adopt -d $(STOW_DIR) -t $(TARGET) -S $$p || true; \
	done
	@echo "[+] 完成，使用 git diff 检查差异"

## 检查受 .stow-local-ignore 保护的根文件完整性 (防止被误改/覆盖后静默丢失)
guard:
	@bad=0; \
	for f in $(STOW_DIR)/* $(STOW_DIR)/.[!.]*; do \
		[ -f "$$f" ] || continue; \
		b=$$(basename "$$f"); \
		[ "$$b" = ".stow-local-ignore" ] && continue; \
		[ -f "$(STOW_DIR)/.stow-local-ignore" ] || continue; \
		hit=0; \
		while IFS= read -r pat; do \
			[ -n "$$pat" ] || continue; \
			[[ "$$b" =~ $$pat ]] && { hit=1; break; }; \
		done < "$(STOW_DIR)/.stow-local-ignore"; \
		[ "$$hit" -eq 1 ] || continue; \
		echo "  受保护: $$b"; \
		if git -C "$(STOW_DIR)" diff --quiet -- "$$b"; then \
			echo "    [ok] 与 git HEAD 一致"; \
		else \
			echo "    [!] 与 git HEAD 不一致 (可能被误改/覆盖)"; \
			echo "        恢复: git -C $(STOW_DIR) restore $$b"; \
			bad=1; \
		fi; \
	done; \
	[ "$$bad" -eq 0 ] && echo "[+] 受保护根文件完好"; \
	exit $$bad

## 检查冲突
check: guard
	@for p in $(PACKAGES); do \
		stow --dotfiles -n -v -d $(STOW_DIR) -t $(TARGET) -S $$p 2>&1; \
	done

## 验证符号链接完整性 (识别 stow 目录折叠与 .stow-local-ignore)
verify:
	@out=$$(mktemp); \
	for p in $(PACKAGES); do \
		if [ ! -d "$$p" ]; then continue; fi; \
		tmp=$$(mktemp); \
		(cd $$p && find . -type f -not -name ".stow-local-ignore") > $$tmp; \
		while IFS= read -r f; do \
			[ "$$f" = "./.gitignore" ] && continue; \
			case "$$f" in \
				*/dot-*) f=$$(echo "$$f" | sed 's|/dot-|/.|g') ;; \
			esac; \
			target="$(TARGET)/$${f#./}"; \
			# 跳过 .stow-local-ignore 排除的文件 (stow 不管理它们) \
			skip=0; \
			if [ -f "$(STOW_DIR)/$$p/.stow-local-ignore" ]; then \
				while IFS= read -r pat; do \
					[ -n "$$pat" ] || continue; \
					if [[ "$$(basename "$$f")" =~ $$pat ]]; then skip=1; break; fi; \
				done < "$(STOW_DIR)/$$p/.stow-local-ignore"; \
			fi; \
			[ "$$skip" -eq 1 ] && continue; \
			if [ ! -e "$$target" ] && [ ! -L "$$target" ]; then \
				echo "  缺失: $$target" >> $$out; \
			elif [ -L "$$target" ] && [ ! -e "$$target" ]; then \
				echo "  悬空: $$target -> $$(readlink $$target)" >> $$out; \
			elif [ ! -L "$$target" ]; then \
				# stow 目录折叠 (祖先目录为符号链接) 内的真实文件是正常形态 \
				d=$$(dirname "$$target"); folded=0; \
				while [ -n "$$d" ] && [ "$$d" != "/" ]; do \
					if [ -L "$$d" ]; then folded=1; break; fi; \
					case "$$d" in "$(STOW_DIR)"/*) break ;; esac; \
					d=$$(dirname "$$d"); \
				done; \
				[ "$$folded" -eq 1 ] || echo "  非符号链接: $$target" >> $$out; \
			fi; \
		done < $$tmp; \
		rm -f $$tmp; \
	done; \
	cat $$out; \
	broken=$$(grep -cE "^  (缺失|悬空):" $$out 2>/dev/null); \
	nonlink=$$(grep -c "^  非符号链接:" $$out 2>/dev/null); \
	: $${broken:=0}; : $${nonlink:=0}; \
	rm -f $$out; \
	if [ "$$broken" -eq 0 ] && [ "$$nonlink" -eq 0 ]; then \
		echo "[+] 所有符号链接健康"; \
	else \
		echo "[-] $$broken 个缺失/悬空, $$nonlink 个非符号链接 (运行 make restow-fresh)"; \
		exit 1; \
	fi

## 导出当前系统安装的包列表
pkglist:
	pacman -Qqet > $(STOW_DIR)/pkglist.txt
	@echo "[+] $(STOW_DIR)/pkglist.txt"

## 从包列表安装软件
deps:
	@if [ -f $(STOW_DIR)/pkglist.txt ]; then \
		sudo pacman -S --needed - < $(STOW_DIR)/pkglist.txt; \
	else \
		echo "[-] pkglist.txt 不存在，请先执行 make pkglist"; \
	fi

## 备份
backup: pkglist
	@echo "[+] 备份完成"

## 清理临时文件
clean:
	find $(STOW_DIR) -type f \( -name "*.swp" -o -name "*.bak" -o -name "*~" \) -delete
	@find $(STOW_DIR) -type d -name "__pycache__" -exec rm -rf {} + 2>/dev/null || true

## 删除包列表备份
purge:
	rm -f $(STOW_DIR)/pkglist.txt

## 安装 git hooks
hooks:
	@for hook in $(STOW_DIR)/scripts/hooks/*; do \
		name=$$(basename $$hook); \
		cp $$hook $(STOW_DIR)/.git/hooks/$$name; \
		chmod +x $(STOW_DIR)/.git/hooks/$$name; \
		echo "  installed .git/hooks/$$name"; \
	done

## 完整安装
install: submodule hooks stow

## 备份 XDG 状态目录 (history 等) 到仓库外的临时位置
xdg-backup:
	@mkdir -p /tmp/dotfiles-xdg-backup/state/zsh
	@mkdir -p /tmp/dotfiles-xdg-backup/cache
	@cp -u ~/.local/state/zsh/history /tmp/dotfiles-xdg-backup/state/zsh/ 2>/dev/null || true
	@echo "[+] 备份到 /tmp/dotfiles-xdg-backup/"

## 恢复 XDG 状态
xdg-restore:
	@mkdir -p ~/.local/state/zsh
	@cp -u /tmp/dotfiles-xdg-backup/state/zsh/history ~/.local/state/zsh/ 2>/dev/null || true
	@echo "[+] 恢复完成"

## 初始化 AI 工具配置
ai-init:
	@if [ ! -f ~/.config/zsh/ai-secrets.sh ]; then \
		cp zsh/.config/zsh/ai-secrets.sh.example ~/.config/zsh/ai-secrets.sh; \
		chmod 600 ~/.config/zsh/ai-secrets.sh; \
		echo "[+] 已生成 ~/.config/zsh/ai-secrets.sh"; \
	else \
		echo "[=] ~/.config/zsh/ai-secrets.sh 已存在"; \
		if grep -qE "^[[:space:]]*#" ~/.config/zsh/ai-secrets.sh && ! grep -qE "^[[:space:]]*export" ~/.config/zsh/ai-secrets.sh; then \
			echo "[!] 警告: secrets 文件全为注释，没有任何 export 语句"; \
			echo "    必须取消注释并填入真实 API key 才能使用 AI 工具"; \
		fi; \
	fi
	@if [ ! -f ~/.claude/settings.json ]; then \
		cp ai/.claude/settings.json.example ~/.claude/settings.json; \
		echo "[+] 已生成 ~/.claude/settings.json (从模板)"; \
	else \
		echo "[=] ~/.claude/settings.json 已存在"; \
	fi
	@if [ ! -f ~/.config/zsh/local.sh ]; then \
		cp zsh/.config/zsh/local.sh.example ~/.config/zsh/local.sh; \
		echo "[+] 已生成 ~/.config/zsh/local.sh (从模板)"; \
	else \
		echo "[=] ~/.config/zsh/local.sh 已存在"; \
	fi
	@echo ""
	@echo "下一步:"
	@echo "  1. 编辑 ~/.config/zsh/ai-secrets.sh 填入真实 API key"
	@echo "  2. 按需编辑 ~/.config/zsh/local.sh (本机 PATH/代理)"
	@echo "  3. 重新加载: source ~/.config/zsh/xdg.sh"
	@echo "  4. 测试: env | grep -E 'ANTHROPIC|OPENAI|GEMINI'"

## 安装 AI skills
skills:
	@if command -v bun >/dev/null 2>&1; then \
		bunx skills add obra/superpowers 2>&1 | tail -3; \
	else \
		echo "[-] 需要 bun: https://bun.sh"; \
	fi

## 验证 AI 配置 (env + opencode 启动)
ai-check:
	@echo "=== secrets 文件 ==="
	@if [ -f ~/.config/zsh/ai-secrets.sh ]; then \
		mode=$$(stat -c %a ~/.config/zsh/ai-secrets.sh); \
		echo "  ~/.config/zsh/ai-secrets.sh (mode $$mode)"; \
		if [ "$$mode" != "600" ]; then echo "  [!] 权限不是 600，请运行 chmod 600"; fi; \
		exports=$$(grep -cE "^[[:space:]]*export" ~/.config/zsh/ai-secrets.sh); \
		echo "  含 $$exports 个有效 export 语句"; \
		if [ "$$exports" -eq 0 ]; then echo "  [!] 警告: 无有效 export, AI 工具无法认证"; fi; \
	else \
		echo "  [-] 文件不存在，请运行 make ai-init"; \
	fi
	@echo ""
	@echo "=== 环境变量 ==="
	@if env | grep -qE "ANTHROPIC|OPENAI|GEMINI"; then \
		env | grep -E "ANTHROPIC|OPENAI|GEMINI" | sed 's/=.*/=***/'; \
	else \
		echo "  [-] 无 AI 环境变量, 请运行: source ~/.config/zsh/xdg.sh"; \
	fi
	@echo ""
	@echo "=== opencode 配置 ==="
	@if [ -f ~/.config/opencode/opencode.jsonc ]; then \
		if grep -q '"model"' ~/.config/opencode/opencode.jsonc; then \
			model=$$(grep '"model"' ~/.config/opencode/opencode.jsonc | head -1); \
			echo "  [+] $$model"; \
		else \
			echo "  [-] 缺少 model 字段"; \
		fi; \
		if grep -q '"baseURL"' ~/.config/opencode/opencode.jsonc; then \
			base=$$(grep '"baseURL"' ~/.config/opencode/opencode.jsonc | head -1); \
			echo "  [+] $$base"; \
		else \
			echo "  [-] 缺少 baseURL (provider 未配置)"; \
		fi; \
	else \
		echo "  [-] 文件不存在, 请运行 make restow"; \
	fi
	@echo ""
	@echo "=== 代理连通性 ==="
	@if [ -n "$$ANTHROPIC_BASE_URL" ]; then \
		curl -sI -o /dev/null -w "  HTTP %{http_code}  ($$ANTHROPIC_BASE_URL)\n" --max-time 5 "$$ANTHROPIC_BASE_URL" 2>&1 || echo "  [-] 不可达"; \
	else \
		echo "  [i] 未设置 ANTHROPIC_BASE_URL"; \
	fi
