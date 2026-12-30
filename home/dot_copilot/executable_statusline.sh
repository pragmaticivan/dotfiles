#!/usr/bin/env bash
set -uo pipefail

command -v jq >/dev/null 2>&1 || {
    printf 'statusline: jq is missing.\n' >&2
    exit 1
}

width=0
[[ ${COLUMNS:-} =~ ^[1-9][0-9]*$ ]] && width=$COLUMNS

role_text_tsv=$(jq -r --argjson width "$width" '
  def clip($n): if length > $n then .[0:$n - 1] + "…" else . end;
  def clean: tostring
    | gsub("(\u001b\\]|\u009d)[^\u0007\u001b\u009c]*(\u0007|\u001b\\\\|\u009c)?"; "")
    | gsub("(\u001b\\[|\u009b)[0-?]*[ -/]*[@-~]?"; "")
    | gsub("[\u0000-\u001f\u007f-\u009f]"; "");
  def bar($p): ([0, ([100, $p] | min)] | max) as $c
    | (($c / 20) | round) as $n
    | ("█" * $n) + ("░" * (5 - $n));

  [
    {role: "project", prio: 1, text: ((.cwd // "" | clean) | split("/") | map(select(. != "")) | last // "" | clip(24))},
    {role: "model", prio: 2, text: ((.model.display_name // .model.id // "") | clean | clip(24))},
    ((.context_window.used_percentage // null) as $u
      | if ($u | type) == "number"
        then {role: (if $u >= 85 then "ctx_high" elif $u >= 60 then "ctx_mid" else "ctx_low" end),
              prio: 1, text: "ctx \(bar($u)) \($u | round)%"}
        else empty end),
    (((.ai_used | if type == "object" then .formatted else . end) // "" | clean) as $a
      | {role: "ai", prio: 3, text: (if $a == "" then "" else "ai \($a | tostring)" end)})
  ]
  | map(select(.text != ""))
  | def total: (map(.text | length) | add // 0) + (((length - 1) | if . < 0 then 0 else . end) * 3);
    if $width > 0 then
      until(total <= $width or length == 0 or (map(.prio) | max) == 1;
            (map(.prio) | max) as $m | map(select(.prio != $m)))
      | (total - $width) as $over
      | if $over > 0 and length > 0 and .[0].role == "project"
        then (.[0].text |= clip([1, length - $over] | max)) else . end
    else . end
  | .[] | "\(.role)\t\(.text)"
' 2>&1) || {
    printf 'statusline: invalid JSON on stdin.\n' >&2
    exit 2
}

out=
while IFS=$'\t' read -r role text; do
    [[ -n ${role} ]] || continue
    case ${role} in
    project | model | ctx_low) code=90 ;;
    ctx_mid) code=33 ;;
    ctx_high) code=31 ;;
    *) code=90 ;;
    esac
    [[ -z ${out} ]] || out+=$'\e[90m · \e[0m'
    out+=$'\e['"${code}m${text}"$'\e[0m'
done <<<"$role_text_tsv"

printf '%s\n' "$out"
