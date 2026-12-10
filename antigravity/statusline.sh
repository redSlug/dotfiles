#!/bin/sh
# Two-line colored status line for Antigravity CLI (matching ~/.claude/statusline-command.sh):
#  ☁ <dir>  <branch> !<dirty>
#  <model> | effort | state | session | 5h bar | wk bar | ctx bar
#
# Quota bars show REMAINING % (matching Antigravity `/usage`), colored green >50%, yellow >20%, red <=20%.
# Context bar shows USED % (green <50%, yellow <80%, red >=80%).
input=$(cat)
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
JQ=$(command -v jq 2>/dev/null || echo /usr/local/Cellar/jq/1.8.0/bin/jq)

# One jq call; tab-delimited with "-" for missing values so spaces & underscores stay intact.
TAB=$(printf '\t')
IFS="$TAB"
# shellcheck disable=SC2046
set -- $(printf '%s' "$input" | "$JQ" -r '
  def q_rem($b):
    if $b == null then "-"
    elif $b.remaining_fraction != null then (($b.remaining_fraction * 100) | tostring)
    elif $b.remaining_percentage != null then ($b.remaining_percentage | tostring)
    elif $b.used_percentage != null then ((100 - $b.used_percentage) | tostring)
    else "-" end;
  def q_sec($b):
    if $b == null then "-"
    elif $b.reset_in_seconds != null then
      (if $b.reset_in_seconds > 0 then ($b.reset_in_seconds | floor | tostring) else "-" end)
    elif $b.resets_at != null then
      ((($b.resets_at - now) | floor) as $s | if $s > 0 then ($s | tostring) else "-" end)
    elif ($b.reset_time | type) == "string" then
      (($b.reset_time | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601? // null) as $t
       | if $t != null and ($t - now) > 0 then (($t - now) | floor | tostring) else "-" end)
    else "-" end;

  (.model.display_name // .model.name // .model.id // "-") as $raw_model |
  (($raw_model | capture("^(?<base>.+?)\\s*\\((?<peff>Low|Medium|High|Minimal|Max)\\)$"; "i")) // null) as $parsed |
  (if $parsed != null then $parsed.base else $raw_model end) as $clean_model |
  ((.model.effort // .effort.level // (if $parsed != null then ($parsed.peff | ascii_downcase) else "-" end)) | tostring | ascii_downcase) as $eff |

  ($raw_model | ascii_downcase) as $mlc |
  (if ($mlc | test("claude|gpt|sonnet|opus|haiku|o1|o3|o4")) then "3p" else "gemini" end) as $pool |
  (.quota // {}) as $q |
  (if $pool == "3p" then
     ($q["3p-5h"] // $q["claude-5h"] // $q["gpt-5h"] // .rate_limits.five_hour // null)
   else
     ($q["gemini-5h"] // .rate_limits.five_hour // null)
   end) as $b5 |
  (if $pool == "3p" then
     ($q["3p-weekly"] // $q["claude-weekly"] // $q["gpt-weekly"] // .rate_limits.seven_day // null)
   else
     ($q["gemini-weekly"] // .rate_limits.seven_day // null)
   end) as $b7 |

  [
    (.workspace.current_dir // .cwd // "-"),
    $clean_model,
    $eff,
    ((.agent_state // (if .thinking.enabled then "thinking" else "-" end)) | tostring),
    (.cost.total_duration_ms // "-" | tostring),
    (.context_window.used_percentage // "-" | tostring),
    q_rem($b5),
    q_sec($b5),
    q_rem($b7),
    q_sec($b7)
  ] | join("\t")
' 2>/dev/null)
unset IFS

[ $# -lt 10 ] && exit 0
cwd=$1; model=$2; effort=$3; state=$4; dur=$5; ctx=$6; h5=$7; h5s=$8; d7=$9; shift 9; d7s=$1

[ "$cwd" = "-" ] && [ "$model" = "-" ] && exit 0

# --- colors (identical palette to ~/.claude/statusline-command.sh) ---
R=$(printf '\033[0m'); DIM=$(printf '\033[2m'); BOLD=$(printf '\033[1m')
CYAN=$(printf '\033[36m'); MAG=$(printf '\033[35m'); BLUE=$(printf '\033[34m')
GRN=$(printf '\033[32m'); YEL=$(printf '\033[33m'); RED=$(printf '\033[31m')

# color for USED % (context): green < 50, yellow < 80, red >= 80
ucolor() { if [ "$1" -ge 80 ]; then printf '%s' "$RED"; elif [ "$1" -ge 50 ]; then printf '%s' "$YEL"; else printf '%s' "$GRN"; fi; }

# color for REMAINING % (quotas): green > 50, yellow > 20, red <= 20
rcolor() { if [ "$1" -le 20 ]; then printf '%s' "$RED"; elif [ "$1" -le 50 ]; then printf '%s' "$YEL"; else printf '%s' "$GRN"; fi; }

# bar <pct> <width> <color> -> colored [████░░░░]
bar() {
  p=$1; w=$2; c=$3
  f=$(( (p * w + 50) / 100 )); [ "$f" -gt "$w" ] && f=$w
  b=""; i=0
  while [ $i -lt $w ]; do
    if [ $i -lt $f ]; then b="${b}█"; else b="${b}░"; fi
    i=$((i + 1))
  done
  printf '%s%s%s' "$DIM[$R" "$c$b$R" "$DIM]$R"
}

# until_reset <seconds_remaining> -> 4h43m / 3d3h / 12m
until_reset() {
  [ "$1" = "-" ] && return
  s=$1; [ "$s" -le 0 ] && return
  d=$((s / 86400)); h=$(((s % 86400) / 3600)); m=$(((s % 3600) / 60))
  if [ $d -gt 0 ]; then printf '%dd%dh' $d $h
  elif [ $h -gt 0 ]; then printf '%dh%dm' $h $m
  else printf '%dm' $m; fi
}

# meter <label> <pct> <width> <mode:rem|used> [reset-seconds]
meter() {
  [ "$2" = "-" ] && return
  p=$(LC_NUMERIC=C printf '%.0f' "$2"); [ "$p" -lt 0 ] && p=0; [ "$p" -gt 100 ] && p=100
  if [ "$4" = "rem" ]; then c=$(rcolor "$p"); else c=$(ucolor "$p"); fi
  out="$DIM$1$R $(bar "$p" "$3" "$c") $c$p%$R"
  t=$(until_reset "${5:--}"); [ -n "$t" ] && out="$out$DIM($t)$R"
  printf '%s' "$out"
}

# --- line 1: dir + git ---
line1=""
if [ "$cwd" != "-" ]; then
  line1="${CYAN}☁  ${BOLD}$(basename "$cwd")${R}"
  branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
  if [ -n "$branch" ]; then
    line1="$line1  ${MAG}$branch${R}"
    dirty=$(git -C "$cwd" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
    [ "$dirty" -gt 0 ] && line1="$line1 ${YEL}!${dirty}${R}"
  fi
fi

# --- line 2: model, effort, state, session, quotas (remaining), context (used) ---
sep=" ${DIM}|${R} "
line2=""
[ "$model" != "-" ] && line2="${BLUE}${model}${R}"
[ "$effort" != "-" ] && line2="$line2${sep}${DIM}effort:${R}$effort"
case "$state" in
  -)        ;;
  idle)     line2="$line2${sep}${DIM}idle${R}" ;;
  thinking) line2="$line2${sep}${MAG}thinking${R}" ;;
  working)  line2="$line2${sep}${CYAN}working${R}" ;;
  tool_use) line2="$line2${sep}${YEL}tool_use${R}" ;;
  error)    line2="$line2${sep}${RED}error${R}" ;;
  *)        line2="$line2${sep}${MAG}${state}${R}" ;;
esac
if [ "$dur" != "-" ]; then
  line2="$line2${sep}${DIM}session:${R}$(( ${dur%.*} / 60000 ))m"
fi
m=$(meter "5h" "$h5" 8 "rem" "$h5s"); [ -n "$m" ] && line2="$line2${sep}$m"
m=$(meter "wk" "$d7" 8 "rem" "$d7s"); [ -n "$m" ] && line2="$line2${sep}$m"
m=$(meter "ctx" "$ctx" 10 "used");    [ -n "$m" ] && line2="$line2${sep}$m"

if [ -n "$line1" ]; then
  printf '%s\n%s' "$line1" "$line2"
else
  printf '%s' "$line2"
fi
