#!/bin/bash
# ai-export —— 把你网页版 AI 的全部对话，变成你的 Markdown
# 交互: ./ai-export.sh     一键: ./ai-export.sh --ai kimi --mode full --yes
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

G=$'\033[32m'; Y=$'\033[33m'; R=$'\033[31m'; C=$'\033[36m'; B=$'\033[1m'; N=$'\033[0m'
say(){ printf '%b\n' "$1"; }
good(){ say "  ${G}✓${N} $1"; }
bad(){ say "  ${R}✗${N} $1"; }
doing(){ say "  ${C}›${N} $1"; }

clear
say "${B}${C}"
say '  ┌──────────────────────────────────┐'
say '  │   ai-export · 对话属于你           │'
say '  └──────────────────────────────────┘'
say "${N}"

# ---------- 1. 环境自检（有现成的用现成的，缺的自动装） ----------
say "${B}① 环境自检${N}"
if command -v brew >/dev/null 2>&1; then good "Homebrew 已安装（现成）"; else
  doing "未检测到 Homebrew（Mac 的应用商店）"
  if [ "$NOASK" = 1 ]; then bad "需要 Homebrew，请先安装: /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""; exit 1; fi
  read -p "  现在自动安装？(y/n) " yn
  case "$yn" in y) doing "安装 Homebrew（约 2 分钟）..."; /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || { bad "安装失败"; exit 1; };; *) bad "没有 Homebrew 无法继续"; exit 1;; esac
fi
if command -v npm >/dev/null 2>&1; then good "Node.js 已安装（现成）"; else
  doing "安装 Node.js..."; brew install -q node >/dev/null 2>&1 && good "Node.js 装好了" || { bad "Node.js 安装失败"; exit 1; }
fi
if command -v jq >/dev/null 2>&1; then good "jq 已安装（现成）"; else
  doing "安装 jq..."; brew install -q jq >/dev/null 2>&1 && good "jq 装好了" || { bad "jq 安装失败"; exit 1; }
fi
if command -v opencli >/dev/null 2>&1; then good "opencli 已安装（现成）"; else
  doing "安装 opencli（浏览器遥控器，约 1 分钟）..."; npm install -g @jackwener/opencli >/dev/null 2>&1 && good "opencli 装好了" || { bad "opencli 安装失败"; exit 1; }
fi
say ""

# ---------- 2. 浏览器桥接 ----------
say "${B}② 浏览器桥接${N}"
if opencli doctor 2>/dev/null | grep -q "Extension: connected"; then good "桥接已连通（现成）"; else
  while : ; do
    doing "Chrome 还没连上 opencli 桥接插件"
    opencli doctor 2>/dev/null | sed 's/^/     /'
    say "     按提示在 Chrome 里装好插件后，回车重新检测（输入 q 退出）"
    read -p "  > " r; [ "$r" = "q" ] && exit 1
    opencli doctor 2>/dev/null | grep -q "Extension: connected" && { good "桥接连通了"; break; }
  done
fi
say ""

# ---------- 3. 选 AI ----------
say "${B}③ 选择要导出的 AI${N}（必须已在 Chrome 登录它的网页版）"
say "   1) Kimi      ${G}已验证全量${N}   2) DeepSeek  ${G}已验证全量${N}"
say "   3) ChatGPT   ${Y}通用·实验${N}    4) Claude    ${Y}通用·实验${N}"
say "   5) Gemini    ${Y}通用·实验${N}    6) Grok      ${Y}通用·实验${N}"
say "   7) 通义千问   ${Y}通用·实验${N}    8) 豆包      ${Y}通用·实验${N}"
say "   9) 腾讯元宝   ${Y}通用·实验${N}"
if [ -z "$AI" ]; then read -p "  输入序号 (1-9): " c; else
  case "$AI" in kimi) c=1;; deepseek) c=2;; chatgpt) c=3;; claude) c=4;; gemini) c=5;; grok) c=6;; qwen) c=7;; doubao) c=8;; yuanbao) c=9;; *) bad "不认识: $AI"; exit 1;; esac
fi
case "$c" in
  1) site=kimi;      label=Kimi;;
  2) site=deepseek;  label=DeepSeek;;
  3) site=chatgpt;   label=ChatGPT;;
  4) site=claude;    label=Claude;;
  5) site=gemini;    label=Gemini;;
  6) site=grok;     label=Grok;;
  7) site=qwen;      label=通义千问;;
  8) site=doubao;    label=豆包;;
  9) site=yuanbao;   label=腾讯元宝;;
  *) bad "无效选择"; exit 1;;
esac
say ""

# ---------- 4. 选模式 ----------
say "${B}④ 选择模式${N}"
say "   1) ${B}纯文本导出${N}   —— 快，只要对话文字"
say "   2) 文字 + 附件导出 —— 稍慢，附件重复的只保留一份"
if [ -z "$MODE" ]; then read -p "  输入序号 (1/2): " m; else
  case "$MODE" in text) m=1;; full) m=2;; *) bad "--mode 只认 text|full"; exit 1;; esac
fi
[ "$m" = 2 ] && mode=full || mode=text
say ""

# ---------- 5. 执行 ----------
say "${B}⑤ 开始导出${N}"
mkdir -p "$BASE"
if [ "$site" = kimi ]; then
  bash "$DIR/exporters/kimi.sh" "$mode"
elif [ "$site" = deepseek ]; then
  bash "$DIR/exporters/deepseek.sh"
else
  bash "$DIR/exporters/generic.sh" "$site"
fi
say ""
say "  结果在: ${B}${BASE}/${site}/${N}（用 Finder 或 glow 打开看）"
