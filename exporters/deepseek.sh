#!/bin/bash
# DeepSeek 导出器：历史 → 全文（含思考过程）→ Markdown
set -u
BASE="${AI_EXPORT_OUT:-$HOME/Downloads/对话导出}/deepseek"
OUT="$BASE/01-会话备份"
mkdir -p "$OUT"; touch "$BASE/.done"

total=$(opencli deepseek history -f json --limit 200 2>/dev/null | jq 'length')
echo "共 $total 个会话"
bar(){ local k=$1 t=$2 w=24 f=$(( t>0 ? w*k/t : 0 )); [ $f -gt $w ] 2>/dev/null && f=$w
  printf '\r  ['
  for ((j=0;j<f;j++)); do printf '#'; done
  for ((j=f;j<w;j++)); do printf '·'; done
  printf '] %d/%d' "$k" "$t"; }
k=0
opencli deepseek history -f json --limit 200 2>/dev/null \
| jq -cr '.[] | [(.Index|tostring), .Title, .Id] | @tsv' \
| while IFS=$'\t' read -r idx title id; do
    k=$((k+1))
    grep -q "^$id$" "$BASE/.done" 2>/dev/null && continue
    safe=$(printf '%s' "$title" | tr '/\:*?"<>|#' '_________' | sed 's/ *$//' | cut -c1-50)
    f="$OUT/$(printf '%03d' "$idx")-${safe}.md"
    n=0; txt=""
    for try in 1 2; do
        txt=$(opencli deepseek detail "$id" -f json 2>/dev/null)
        n=$(jq 'length' <<<"$txt" 2>/dev/null)
        if [ -n "$n" ] && [ "$n" -gt 0 ] 2>/dev/null; then break; fi
        sleep 2
    done
    if [ -n "$n" ] && [ "$n" -gt 0 ] 2>/dev/null; then
        { echo "# $title"; echo; echo "> Id: \`$id\`  "; echo "> 消息数: ${n}"; echo
          jq -r '.[] | "## " + (.Role|ascii_upcase) + "\n\n" + (.Text // "") + "\n"' <<<"$txt"; } > "$f"
        echo "$id" >> "$BASE/.done"
        bar $k $total
    else
        echo ""; echo "  ✖ 失败 $title"
    fi
    sleep 1
done
echo "== 完成：成功 $(wc -l < "$BASE/.done" | tr -d ' ') / ${total} =="
