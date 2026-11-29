#!/bin/bash
# Antigravity CLI 自定义状态栏（仿 Claude Code 状态栏；仅依赖 jq，无网络访问）
# 第 1 行：模型 │ 思考强度 │ 上下文进度条 + 剩余 token │ token 速度 │ 状态
# 第 2 行：5 小时 / 每周额度（按当前模型选 Gemini 或第三方额度桶）
# 第 3 行：按当前状态推荐的快捷键 / 命令
# 说明：agy 只在每次模型调用结束后更新 token 计数，且不提供 API 耗时，
#      所以速度 = 本次新增输出 token ÷ 从开始工作到计数更新的用时（含思考与工具时间，偏保守）。
in=$(cat)
IFS=$'\t' read -r cid model effort state pct size tin tout mode width < <(jq -r '[
  ((.conversation_id // "") | if . == "" then "none" else gsub("[^A-Za-z0-9-]";"") end),
  ((.model.display_name // "?") | sub(" *\\([^)]*\\)$";"")),
  (.model.effort // "-"),
  (.agent_state // "idle"),
  ((.context_window.used_percentage // 0) | floor),
  (.context_window.context_window_size // 0),
  (.context_window.total_input_tokens // 0),
  (.context_window.total_output_tokens // 0),
  (.cycle_mode // "-"),
  (.terminal_width // 120)
] | @tsv' <<<"$in")

# 第三方模型（Claude、GPT 等）用 3p 额度桶，否则用 gemini 额度桶
case "$model" in *[Gg]emini*) qp="gemini" ;; *) qp="3p" ;; esac
IFS=$'\t' read -r f5 s5 fw sw < <(jq -r --arg p "$qp" '[
  ((.quota[$p+"-5h"].remaining_fraction // -1) * 100 | floor),
  (.quota[$p+"-5h"].reset_in_seconds // 0),
  ((.quota[$p+"-weekly"].remaining_fraction // -1) * 100 | floor),
  (.quota[$p+"-weekly"].reset_in_seconds // 0)
] | @tsv' <<<"$in")

# ── token 速度：记录进入 working 的时刻和上次计数，输出 token 增加时算一次 ──
now_ms=$(perl -MTime::HiRes=time -e 'printf "%d", time*1000')
sdir="${TMPDIR:-/tmp}/agy-statusline"; mkdir -p "$sdir"
sf="$sdir/$cid"
po=""; pt=""; pst=""; ws=""; last=0
[ -f "$sf" ] && read -r po pt pst ws last < "$sf"
[ -z "$po" ] && { po=$tout; pt=$now_ms; pst=$state; ws=0; last=0; }
# idle → working：记下开始时刻
if [ "$state" = working ] && [ "$pst" != working ]; then ws=$now_ms; fi
if [ "$tout" -gt "$po" ]; then
  start=$ws; [ "${start:-0}" -le 0 ] && start=$pt
  [ "$pt" -gt "$start" ] && start=$pt          # 同一轮多次模型调用：从上次更新算起
  el=$(( now_ms - start ))
  [ "$el" -gt 300 ] && last=$(awk -v d="$((tout-po))" -v t="$el" 'BEGIN{printf "%.0f", d/(t/1000)}')
  pt=$now_ms
fi
echo "$tout $pt $state $ws $last" > "$sf"
speed=${last:-0}

# ── 配色 ──
R=$'\033[0m'; D=$'\033[2m'; B=$'\033[1m'
col() { if [ "$1" -ge 80 ]; then echo $'\033[38;5;203m'; elif [ "$1" -ge 50 ]; then echo $'\033[38;5;221m'; else echo $'\033[38;5;114m'; fi; }
SEP="${D} │ ${R}"
hum() { awk -v u="$1" 'BEGIN{ if(u>=1e6)printf "%.1fM",u/1e6; else if(u>=1e3)printf "%.0fk",u/1e3; else printf "%d",u }'; }

# ── 上下文进度条（10 格）+ 剩余 token ──
filled=$(( (pct + 5) / 10 )); [ $filled -gt 10 ] && filled=10
bar=""; for ((i=0;i<10;i++)); do [ $i -lt $filled ] && bar+="█" || bar+="░"; done
used=$tin; [ "$used" -eq 0 ] && used=$(( pct * size / 100 ))
left=$(( size - used )); [ $left -lt 0 ] && left=0
cc=$(col "$pct")
ctx="${cc}${bar}${R} $(printf '%3s' "$pct")% ${D}$(hum "$used")/$(hum "$size")${R} ${D}剩${R} ${cc}$(hum "$left")${R}"

# ── 思考强度 ──
case "$effort" in
  ""|-|none|off) th="${D}◇ 思考 关${R}" ;;
  *) th=$'\033[38;5;141m'"◆ 思考 ${effort}${R}" ;;
esac

# ── 速度 ──
if [ "$speed" -gt 0 ] && [ "$speed" -lt 15 ]; then sc=$'\033[38;5;221m'; else sc=$'\033[38;5;114m'; fi
if [ "$speed" -gt 0 ]; then sp="${sc}⚡ $(printf '%3s' "$speed") tok/s${R}"; else sp="${D}⚡   - tok/s${R}"; fi

# ── 状态 ──
case "$state" in
  working) st=$'\033[38;5;75m'"● 工作中${R}" ;;
  idle)    st="${D}○ 空闲${R}" ;;
  *)       st="${D}… ${state}${R}" ;;
esac

line1="${B}\033[38;5;75m${model}${R}${SEP}${th}${SEP}${ctx}${SEP}${sp}"
# 终端较窄时省略状态段，避免第一行被截断
[ "$width" -ge 96 ] && line1+="${SEP}${st}"

# ── 额度（剩余百分比 + 重置倒计时）──
fmt() { local s=$1; [ "$s" -le 0 ] && { echo "--"; return; }
  local d=$((s/86400)) h=$((s%86400/3600)) m=$((s%3600/60)); if [ $d -gt 0 ]; then echo "${d}d${h}h"; else echo "${h}h${m}m"; fi; }
q() { local u=$((100-$2)); printf "%s%s%s %s%3s%%%s 已用 · 剩 %s%3s%%%s %s↻ %s%s" "$B" "$1" "$R" "$(col "$u")" "$u" "$R" "$(col "$u")" "$2" "$R" "$D" "$(fmt "$3")" "$R"; }
qn="Gemini"; [ "$qp" = 3p ] && qn="第三方模型"
if [ "$f5" -lt 0 ] && [ "$fw" -lt 0 ]; then line2="${D}额度：暂无数据${R}"
else
  line2="${D}${qn}额度${R} "
  [ "$f5" -ge 0 ] && line2+="$(q "5小时" "$f5" "$s5")"
  [ "$f5" -ge 0 ] && [ "$fw" -ge 0 ] && line2+="$SEP"
  [ "$fw" -ge 0 ] && line2+="$(q "每周" "$fw" "$sw")"
fi

# ── 快捷键推荐（按优先级，命中即止；否则 15 秒轮换）──
u5=$((100-f5))
if   [ "$pct" -ge 85 ]; then tip="上下文将满 → 输入 /compact 压缩，或 /clear 开新对话"
elif [ "$pct" -ge 60 ]; then tip="上下文已过半 → /compact 压缩可保持回答质量"
elif [ "$f5" -ge 0 ] && [ "$u5" -ge 80 ]; then tip="5 小时额度紧张 → /model 换个模型或降低思考强度"
elif [ "$speed" -gt 0 ] && [ "$speed" -lt 15 ] && { [ "$effort" = high ] || [ "$effort" = xhigh ] || [ "$effort" = max ]; }; then
  tip="生成偏慢 → /model 用 ←/→ 降低思考强度可提速"
elif [ "$state" = working ]; then tip="Esc 取消当前操作 · Ctrl+O 展开工具输出"
else
  tips=("Shift+Tab 切换执行模式（当前 ${mode}）" "Ctrl+O 展开/折叠工具输出" "/model 切换模型与思考强度"
        "/context 查看上下文占用" "/usage 查看额度" "/diff 查看本次改动" "/resume 恢复历史对话"
        "/compact 手动压缩上下文" "Ctrl+C 中断，连按两次退出")
  tip="${tips[$(( $(date +%s) / 15 % ${#tips[@]} ))]}"
fi
printf "%b\n%b\n${D}⌨  %s${R}" "$line1" "$line2" "$tip"
