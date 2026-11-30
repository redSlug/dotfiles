#!/bin/sh
# Two-line colored status line:
#  ☁ <dir>  <branch> !<dirty>
#  <model> | effort | thinking | session | 5h bar | 7d bar | ctx bar
input=$(cat)
JQ=$(command -v jq 2>/dev/null || echo /usr/local/Cellar/jq/1.8.0/bin/jq)

# One jq call; "-" marks a missing value so `read` keeps field positions.
set -- $(echo "$input" | "$JQ" -r '[
  (.workspace.current_dir // .cwd // "-" | gsub(" "; "_")),
  (.model.display_name // "-" | gsub(" "; "_")),
  (.effort.level // "-"),
  (if .thinking.enabled then "on" else "off" end),
  (.cost.total_duration_ms // "-"),
  (.context_window.used_percentage // "-"),
  (.rate_limits.five_hour.used_percentage // "-"),
  (.rate_limits.five_hour.resets_at // "-"),
  (.rate_limits.seven_day.used_percentage // "-"),
  (.rate_limits.seven_day.resets_at // "-")
] | join(" ")')
cwd=$(echo "$1" | tr '_' ' '); model=$(echo "$2" | tr '_' ' ')
effort=$3; thinking=$4; dur=$5; ctx=$6; h5=$7; h5r=$8; d7=$9; shift 9; d7r=$1

[ "$cwd" = "-" ] && exit 0

# --- colors ---
R=$(printf '\033[0m'); DIM=$(printf '\033[2m'); BOLD=$(printf '\033[1m')
CYAN=$(printf '\033[36m'); MAG=$(printf '\033[35m'); BLUE=$(printf '\033[34m')
GRN=$(printf '\033[32m'); YEL=$(printf '\033[33m'); RED=$(printf '\033[31m')

# color for a percentage: green < 50, yellow < 80, red otherwise
pcolor() { if [ "$1" -ge 80 ]; then printf '%s' "$RED"; elif [ "$1" -ge 50 ]; then printf '%s' "$YEL"; else printf '%s' "$GRN"; fi; }

# bar <pct> <width> -> colored [████░░░░]
bar() {
  p=$(printf '%.0f' "$1"); w=$2; f=$(( p * w / 100 )); [ "$f" -gt "$w" ] && f=$w
  c=$(pcolor "$p"); b=""; i=0
  while [ $i -lt $w ]; do
    if [ $i -lt $f ]; then b="${b}█"; else b="${b}░"; fi
    i=$((i + 1))
  done
  printf '%s%s%s%s' "$DIM[$R" "$c$b$R" "$DIM]$R" ""
}

# until <epoch> -> 4h43m / 3d3h / 12m
until_reset() {
  [ "$1" = "-" ] && return
  s=$(( $1 - $(date +%s) )); [ "$s" -lt 0 ] && s=0
  d=$((s / 86400)); h=$(((s % 86400) / 3600)); m=$(((s % 3600) / 60))
  if [ $d -gt 0 ]; then printf '%dd%dh' $d $h
  elif [ $h -gt 0 ]; then printf '%dh%dm' $h $m
  else printf '%dm' $m; fi
}

meter() { # label pct width [reset-epoch]
  [ "$2" = "-" ] && return
  p=$(printf '%.0f' "$2"); c=$(pcolor "$p")
  out="$DIM$1$R $(bar "$p" "$3") $c$p%$R"
  t=$(until_reset "${4:--}"); [ -n "$t" ] && out="$out$DIM($t)$R"
  printf '%s' "$out"
}

# --- line 1: dir + git ---
line1="${CYAN}☁  ${BOLD}$(basename "$cwd")${R}"
branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
if [ -n "$branch" ]; then
  line1="$line1  ${MAG}$branch${R}"
  dirty=$(git -C "$cwd" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
  [ "$dirty" -gt 0 ] && line1="$line1 ${YEL}!${dirty}${R}"
fi

# --- line 2: model, mode, usage ---
sep=" ${DIM}|${R} "
line2=""
[ "$model" != "-" ] && line2="${BLUE}${model}${R}"
[ "$effort" != "-" ] && line2="$line2${sep}${DIM}effort:${R}$effort"
[ "$thinking" = "on" ] && line2="$line2${sep}${MAG}thinking${R}"
if [ "$dur" != "-" ]; then
  line2="$line2${sep}${DIM}session:${R}$(( ${dur%.*} / 60000 ))m"
fi
m=$(meter "5h" "$h5" 8 "$h5r");  [ -n "$m" ] && line2="$line2${sep}$m"
m=$(meter "wk" "$d7" 8 "$d7r");  [ -n "$m" ] && line2="$line2${sep}$m"
m=$(meter "ctx" "$ctx" 10);      [ -n "$m" ] && line2="$line2${sep}$m"

printf '%s\n%s' "$line1" "$line2"
