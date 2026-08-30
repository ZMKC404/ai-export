#!/bin/bash
# Kimi 导出器（TUI 版）：收集清单 → 接口级全量文字 [→ 附件+去重] → 按月分箱
# 用法: kimi.sh [text|full]
set -u
MODE="${1:-text}"
BASE="${AI_EXPORT_OUT:-$HOME/Downloads/对话导出}/kimi"
OUT="$BASE/01-会话备份"
REC="$BASE/03-运行记录"; [ -d "$REC" ] || REC="$BASE/.records"
LIST="$REC/chat_list.json"
REG="$REC/附件哈希表.tsv"          # 去重表：内容指纹 → 首次保存路径
DL="$HOME/Downloads"
mkdir -p "$OUT" "$REC"; touch "$REC/.done"; touch "$REG"

TAB=$(opencli browser kimi open "https://www.kimi.com/" 2>/dev/null | jq -r '.page')
[ -z "$TAB" ] || [ "$TAB" = "null" ] && { echo "✖ 桥接不通"; exit 1; }

# ---------- 1. 收集会话清单 ----------
echo "① 收集全部会话清单（滚动到底）..."
JS='JSON.stringify([...document.querySelectorAll("a[href*=\"/chat/\"]")].map(a=>{const m=a.href.match(/chat\/([0-9a-f-]{20,60})/);return m?{id:m[1],t:Array.from(a.textContent.trim().replace(/\s+/g," ")).slice(0,80).join("")}:null}).filter(Boolean))'
opencli browser kimi eval "history.pushState({},'','/chat/history');dispatchEvent(new PopStateEvent('popstate'));1" --tab "$TAB" >/dev/null 2>&1
sleep 3
prev=-1; same=0
for i in $(seq 1 40); do
  opencli browser kimi eval "$JS" --tab "$TAB" 2>/dev/null > /tmp/kimi_links.json
  cnt=$(jq 'length' /tmp/kimi_links.json 2>/dev/null || echo 0)
  if [ "$cnt" -gt 0 ] && [ "$cnt" = "$prev" ]; then same=$((same+1)); else same=0; fi
  [ "$same" -ge 2 ] && break
  prev=$cnt
  opencli browser kimi scroll down --tab "$TAB" >/dev/null 2>&1
  sleep 1.5
done
jq 'unique_by(.id)' /tmp/kimi_links.json > "$LIST"
total=$(jq 'length' "$LIST")
echo "   共 $total 个会话"

# ---------- 2. 去重下载助手 ----------
dedup_keep(){ # $1=已下载到本地的文件，重复则删除
  local f="$1" h
  h=$(md5 -q "$f")
  if grep -q "^$h	" "$REG" 2>/dev/null; then rm -f "$f"; return 1; fi
  printf '%s\t%s\n' "$h" "${f#"$OUT"/}" >> "$REG"; return 0
}

# ---------- 3. 逐会话导出 ----------
echo "② 全量导出（2~5 秒/个，随时 Ctrl-C，重跑自动续）"
bar(){ local k=$1 t=$2 w=24 f=$(( t>0 ? w*k/t : 0 )); [ $f -gt $w ] 2>/dev/null && f=$w
  printf '\r  ['
  for ((j=0;j<f;j++)); do printf '#'; done
  for ((j=f;j<w;j++)); do printf '·'; done
  printf '] %d/%d' "$k" "$t"; }
k=0
jq -cr '.[] | [.id, .t] | @tsv' "$LIST" | while IFS=$'\t' read -r id t; do
  k=$((k+1))
  grep -q "^$id$" "$REC/.done" 2>/dev/null && continue
  tmp="/tmp/kimi_msg_$id.json"; ok=0; n=0
  for try in 1 2 3; do
    if [ "$try" = 1 ]; then
      opencli browser kimi eval "history.pushState({},'','/chat/$id');dispatchEvent(new PopStateEvent('popstate'));1" --tab "$TAB" >/dev/null 2>&1
      sleep 2
    else
      opencli browser kimi open "https://www.kimi.com/" --tab "$TAB" >/dev/null 2>&1
      opencli browser kimi open "https://www.kimi.com/chat/$id" --tab "$TAB" >/dev/null 2>&1
      sleep 4
    fi
    key=$(opencli browser kimi network --since 12s --tab "$TAB" 2>/dev/null \
          | jq -r '.entries[].key // empty' | grep 'ChatService/ListMessages' | tail -1)
    [ -z "$key" ] && { sleep 2; continue; }
    opencli browser kimi network --detail "$key" --tab "$TAB" 2>/dev/null > "$tmp"
    n=$(jq '.body.messages | length' "$tmp" 2>/dev/null)
    if [ -n "$n" ] && [ "$n" -gt 0 ] 2>/dev/null; then ok=1; break; fi
    sleep 2
  done
  [ "$ok" != 1 ] && { echo ""; echo "  ✖ 失败 $t"; echo "$id $t" >> "$REC/.failed"; continue; }

  d=$(jq -r '.body.messages | map(.createTime // empty) | min | .[0:10]' "$tmp" 2>/dev/null)
  [ -z "$d" ] && d="未知日期"
  safe=$(printf '%s' "$t" | tr '/\:*?"<>|#' '_________' | sed 's/ *$//' | cut -c1-50)
  mon=${d:0:7}; mkdir -p "$OUT/$mon"
  f="$OUT/$mon/${d}-${safe}-${id:0:8}.md"
  {
    echo "# $t"; echo
    echo "> ChatId: \`$id\`  "; echo "> 日期: $d  "; echo "> 消息数: ${n}（接口全量）"; echo
    jq -rj '.body.messages | sort_by(.createTime) | .[] |
        ([ (.blocks[]?.text // empty)
           | if type=="object" then (.content // "")
             elif type=="string" then . else empty end ] | join("\n\n")) as $txt
        | select($txt != "")
        | "## " + (.role|ascii_upcase) + "\n\n" + $txt + "\n"' "$tmp"
  } > "$f"

  # ---------- 附件（仅 full 模式） ----------
  att=0
  if [ "$MODE" = full ]; then
    t2="$OUT/$mon/${d}-${safe}-附件"; mkdir -p "$t2"
    # 引用文件 + 生成图（curl 直下）
    {
      jq -r '[.. | objects | select(has("downloadUrl")) | .downloadUrl] | unique | .[]' "$tmp" 2>/dev/null
      grep -hoE 'https?://kimi-web-img\.moonshot\.cn/imagegen/[^"\\ ]+' "$tmp" 2>/dev/null | sort -u
    } | sort -u | while IFS= read -r u; do
      nm=$(basename "${u%%\?*}")
      curl -sL --max-time 40 --max-filesize 52428800 -o "$t2/.dl" "$u" 2>/dev/null
      [ -s "$t2/.dl" ] && dedup_keep "$t2/.dl" && mv "$t2/.dl" "$t2/$nm" || rm -f "$t2/.dl"
    done
    # 用户上传（浏览器会话批量下载）
    ups=$(grep -hoE 'https?://www\.kimi\.com/apiv2-files/[^"\\ ]+' "$tmp" 2>/dev/null | sort -u)
    if [ -n "$ups" ]; then
      js_urls=""
      while IFS= read -r u; do
        nm=$(printf '%s' "$u" | grep -oE 'filename=[^&"\\]+' | sed 's/filename=//')
        [ -z "$nm" ] && nm=$(printf '%s' "$u" | md5 | cut -c1-16)
        js_urls="$js_urls{u:\"$u\",n:\"${id:0:8}_$nm\"},"
      done <<<"$ups"
      js="(async()=>{const us=[${js_urls%,}];const rs=await Promise.all(us.map(async x=>{try{const r=await fetch(x.u);if(!r.ok)return 0;const b=await r.blob();const a=document.createElement('a');a.href=URL.createObjectURL(b);a.download=x.n;document.body.appendChild(a);a.click();a.remove();return 1}catch(e){return 0}}));return 'ok:'+rs.filter(Boolean).length})()"
      opencli browser kimi eval "$js" --tab "$TAB" >/dev/null 2>&1
      n_up=$(printf '%s\n' "$ups" | grep -c .)
      sleep $(( n_up > 5 ? n_up / 3 + 3 : 4 ))
      for a in "$DL/${id:0:8}_"*; do
        [ -e "$a" ] || continue
        an=$(basename "$a"); an=${an#${id:0:8}_}
        if dedup_keep "$a"; then mv "$a" "$t2/$an"; else :; fi
      done
    fi
    att=$(find "$t2" -type f | grep -c .)
    [ "$att" = 0 ] 2>/dev/null && rmdir "$t2" 2>/dev/null
    if [ "$att" -gt 0 ] 2>/dev/null; then
      { echo; echo '---'; echo; echo "## 📎 附件（${att} 个，已去重）"; echo
        echo "已下载到：\`${d}-${safe}-附件/\`（就在本文件旁边）"; echo
        find "$t2" -type f -exec basename {} \; | sort | sed 's/^/- /'; } >> "$f"
    fi
  fi
  echo "$id" >> "$REC/.done"
  bar $k $total
done
ok_n=$(wc -l < "$REC/.done" | tr -d ' ')
echo "== 完成：成功 ${ok_n} / ${total} =="