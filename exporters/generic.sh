#!/bin/bash
# 通用导出器（实验性）：任何 opencli 支持 history/detail 的 AI 站点
# 用法: generic.sh <站点名>  如 chatgpt claude gemini grok qwen doubao yuanbao
set -u
site="$1"
BASE="${AI_EXPORT_OUT:-$HOME/Downloads/对话导出}/$site"
OUT="$BASE/01-会话备份"
mkdir -p "$OUT"; touch "$BASE/.done"

opencli "$site" status >/dev/null 2>&1 || { echo "✗ $site 未登录或页面打不开（先在 Chrome 登录它）"; exit 1; }
list=$(opencli "$site" history -f json --limit 200 2>/dev/null)
total=$(jq 'length' <<<"$list" 2>/dev/null)
[ "${total:-0}" -gt 0 ] 2>/dev/null || { echo "✗ 读不到会话清单"; exit 1; }
echo "共 $total 个会话"
bar(){ local k=$1 t=$2 w=24 f=$(( t>0 ? w*k/t : 0 )); [ $f -gt $w ] 2>/dev/null && f=$w
  printf '\r  ['
  for ((j=0;j<f;j++)); do printf '#'; done
  for ((j=f;j<w;j++)); do printf '·'; done
  printf '] %d/%d' "$k" "$t"; }
k=0
jq -cr '.[] | [((.Index // 0)|tostring), (.Title // .title // "无标题"), (.ChatId // .Id // .id // "")] | @tsv' <<<"$list" \
| while IFS=$'\t' read -r idx title id; do
    k=$((k+1))
    [ -z "$id" ] && continue
    grep -q "^$id$" "$BASE/.done" 2>/dev/null && continue
    safe=$(printf '%s' "$title" | tr '/\:*?"<>|#' '_________' | sed 's/ *$//' | cut -c1-50)
    f="$OUT/$(printf '%03d' "$idx")-${safe}.md"
    txt=""; n=0
    for try in 1 2; do
        txt=$(opencli "$site" detail "$id" -f json 2>/dev/null)
        n=$(jq 'length' <<<"$txt" 2>/dev/null)
        if [ -n "$n" ] && [ "$n" -gt 0 ] 2>/dev/null; then break; fi
        sleep 2
    done
    if [ -n "$n" ] && [ "$n" -gt 0 ] 2>/dev/null; then
        { echo "# $title"; echo; echo "> Id: \`$id\`  "; echo "> 消息数: ${n}"; echo
          jq -r '.[] | "## " + ((.Role // .role // "?")|ascii_upcase) + "\n\n" + ((.Text // .text // "")|tostring) + "\n"' <<<"$txt"; } > "$f"
        echo "$id" >> "$BASE/.done"
        bar $k $total
    else
        echo ""; echo "  ✖ 失败 $title"
    fi
    sleep 1
done
echo "== 完成：成功 $(wc -l < "$BASE/.done" | tr -d ' ') / ${total} =="
