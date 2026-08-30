#!/bin/bash
# ai-export —— 把你网页版 AI 的全部对话，变成你的 Markdown
# 交互: ./ai-export.sh       无人值守: ./ai-export.sh --ai kimi --mode full --yes
set -u
DIR="$(cd "$(dirname "$0")" && pwd)"
BASE="${AI_EXPORT_OUT:-$HOME/Downloads/对话导出}"
AI=""; MODE=""; NOASK=0
while [ $# -gt 0 ]; do case "$1" in
  --ai) AI="$2"; shift 2;;
  --mode) MODE="$2"; shift 2;;
  --yes) NOASK=1; shift;;
  *) shift;;
esac; done

G=$'\033[32m'; Y=$'\033[33m'; R=$'\033[31m'; C=$'\033[36m'; B=$'\033[1m'; D=$'\033[2m'; N=$'\033[0m'
say(){ printf '%b\n' "$1"; }
good(){ say "  ${G}✓${N} $1"; }
bad(){  say "  ${R}✗${N} $1"; }
ask(){  printf '  %s' "$1"; read -r "$2" 2>/dev/null || true; }
hdr(){  say "\n${B}${C}━━ $1 ━━━━━━━━━━━━━━━━━━━━━━━${N}"; }

# 转圈执行：spin "提示语" 命令...
spin(){
  local msg="$1"; shift
  "$@" >/dev/null 2>&1 & local p=$!
  local i=0; local fr=('|' '/' '—' '\')
  while kill -0 "$p" 2>/dev/null; do
    printf '\r  %s %s' "${fr[$((i++ % 4))]}" "$msg"; sleep 0.15
  done
  wait "$p"
}

clear
say "${B}${C}"
say '   ▄▀█ ▀▄▀ █▀▀ █▀█ █▀▄▀█    █▀█ █▀█ █▀█ █▀█ █▀█ █▀█'
say '   █▀█ █░█ ██▄ ██▄█ █ ▀ █    █▀▄ █▄█ ██▄ █▀▄ ██▄ █▄█'
say "${N}   ${D}九个网页版 AI，一条命令，对话属于你。${N}"

# ---------- ① 环境自检 ----------
hdr "① 环境自检"
if command -v brew >/dev/null 2>&1; then good "Homebrew（现成）"; else
  say "  ${Y}›${N} 未检测到 Homebrew（Mac 的应用商店）"
  if [ "$NOASK" = 1 ]; then bad "需要 Homebrew：/bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""; exit 1; fi
  ask "现在自动安装？(y/n) " yn
  case "$yn" in
    y) spin "安装 Homebrew（约 2 分钟）..." /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" && good "Homebrew 装好了" || { bad "安装失败"; exit 1; };;
    *) bad "没有 Homebrew 无法继续"; exit 1;;
  esac
fi
command -v npm >/dev/null 2>&1 && good "Node.js（现成）" || { spin "安装 Node.js..." brew install -q node && good "Node.js 装好了" || { bad "Node.js 安装失败"; exit 1; }; }
command -v jq  >/dev/null 2>&1 && good "jq（现成）"      || { spin "安装 jq..." brew install -q jq && good "jq 装好了" || { bad "jq 安装失败"; exit 1; }; }
command -v opencli >/dev/null 2>&1 && good "opencli（现成）" || { spin "安装 opencli（浏览器遥控器，约 1 分钟）..." npm install -g @jackwener/opencli && good "opencli 装好了" || { bad "opencli 安装失败"; exit 1; }; }

# ---------- ② 浏览器桥接 ----------
hdr "② 浏览器桥接"
if opencli doctor 2>/dev/null | grep -q "Extension: connected"; then good "已连通（现成）"; else
  while :; do
    say "  ${Y}›${N} Chrome 还没连上 opencli 桥接插件，按提示装好它："
    opencli doctor 2>/dev/null | sed 's/^/    /'
    ask "装好后回车重新检测（输入 q 退出） " r
    [ "$r" = "q" ] && exit 1
    opencli doctor 2>/dev/null | grep -q "Extension: connected" && { good "桥接连通了"; break; }
  done
fi

# ---------- ③ 选择 AI ----------
hdr "③ 选择要导出的 AI"
say "  ${D}必须已在 Chrome 登录它的网页版${N}"
say ""
say "   ${B}1) Kimi${N}     ${G}已验证全量${N}      ${B}2) DeepSeek${N} ${G}已验证全量${N}"
say "   3) ChatGPT   ${Y}通用·实验${N}     4) Claude    ${Y}通用·实验${N}"
say "   5) Gemini    ${Y}通用·实验${N}     6) Grok      ${Y}通用·实验${N}"
say "   7) 通义千问   ${Y}通用·实验${N}     8) 豆包       ${Y}通用·实验${N}"
say "   9) 腾讯元宝   ${Y}通用·实验${N}"
if [ -z "$AI" ]; then ask "输入序号 (1-9): " c; else
  case "$AI" in
    kimi) c=1;; deepseek) c=2;; chatgpt) c=3;; claude) c=4;; gemini) c=5;; grok) c=6;; qwen) c=7;; doubao) c=8;; yuanbao) c=9;;
    *) bad "不认识: $AI"; exit 1;;
  esac
fi
case "$c" in
  1) site=kimi;; 2) site=deepseek;; 3) site=chatgpt;; 4) site=claude;; 5) site=gemini;;
  6) site=grok;; 7) site=qwen;; 8) site=doubao;; 9) site=yuanbao;; *) bad "无效选择"; exit 1;;
esac

# ---------- ④ 选择模式 ----------
hdr "④ 选择模式"
say "   ${B}1) 纯文本导出${N}   ${D}—— 快，只要对话文字${N}"
say "   2) 文字 + 附件   ${D}—— 附件重复的只保留一份${N}"
if [ -z "$MODE" ]; then ask "输入序号 (1/2，回车默认1): " m; else
  case "$MODE" in text) m=1;; full) m=2;; *) bad "--mode 只认 text|full"; exit 1;; esac
fi
[ "$m" = 2 ] && mode=full || mode=text

# ---------- ⑤ 执行 ----------
hdr "⑤ 开始导出"
mkdir -p "$BASE"
if [ "$site" = kimi ]; then       bash "$DIR/exporters/kimi.sh" "$mode"
elif [ "$site" = deepseek ]; then bash "$DIR/exporters/deepseek.sh"
else                              bash "$DIR/exporters/generic.sh" "$site"
fi

# ---------- 完成 ----------
say ""
say "  ${G}完成。${N}你的对话在本机："
say "  ${B}$BASE/$site/${N}"
say "  ${D}用 Finder 或 glow 打开看；中断了重跑同一条命令会自动续。${N}"
