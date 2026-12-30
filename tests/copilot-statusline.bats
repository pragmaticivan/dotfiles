#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

setup() {
    STATUSLINE="${BATS_TEST_DIRNAME}/../home/dot_copilot/executable_statusline.sh"
    FULL='{"cwd":"/Users/me/src/chezmoi","model":{"id":"m1","display_name":"Claude Opus"},"context_window":{"used_percentage":42.4},"ai_used":{"formatted":"1.2k"}}'
}

plain() {
    printf '%s' "$1" | sed -E $'s/\x1b\\[[0-9;]*m//g'
}

line() {
    run bash "$STATUSLINE" <<<"$1"
    [ "$status" -eq 0 ]
}

@test "full payload shows every segment" {
    line "$FULL"
    [ "$(plain "$output")" = "chezmoi · Claude Opus · ctx ██░░░ 42% · ai 1.2k" ]
    [ "$output" = $'\e[90mchezmoi\e[0m\e[90m · \e[0m\e[90mClaude Opus\e[0m\e[90m · \e[0m\e[90mctx ██░░░ 42%\e[0m\e[90m · \e[0m\e[90mai 1.2k\e[0m' ]
}

@test "context color follows the thresholds" {
    line '{"context_window":{"used_percentage":70}}'
    [[ $output == *$'\e[33mctx'* ]]
    line '{"context_window":{"used_percentage":95}}'
    [[ $output == *$'\e[31mctx'* ]]
}

@test "falls back to the model id and a string ai value" {
    line '{"model":{"id":"gpt-x"},"ai_used":"7"}'
    [ "$(plain "$output")" = "gpt-x · ai 7" ]
}

@test "omits missing segments without a dangling separator" {
    line '{"cwd":"/work/app/","context_window":{"used_percentage":10}}'
    [ "$(plain "$output")" = "app · ctx █░░░░ 10%" ]
    line '{"model":{"display_name":"M"}}'
    [ "$(plain "$output")" = "M" ]
    line '{}'
    [ -z "$(plain "$output")" ]
}

@test "narrow width drops ai usage, then model" {
    COLUMNS=40 line "$FULL"
    [ "$(plain "$output")" = "chezmoi · Claude Opus · ctx ██░░░ 42%" ]
    COLUMNS=25 line "$FULL"
    [ "$(plain "$output")" = "chezmoi · ctx ██░░░ 42%" ]
}

@test "the visible width never exceeds a tiny COLUMNS" {
    COLUMNS=20 line '{"cwd":"/a/averyveryverylongprojectname","context_window":{"used_percentage":42}}'
    local visible
    visible=$(plain "$output")
    [ "${#visible}" -le 20 ]
}

@test "truncates a long project and model name" {
    line '{"cwd":"/a/abcdefghijklmnopqrstuvwxyz0123","model":{"display_name":"abcdefghijklmnopqrstuvwxyz0123"}}'
    [ "$(plain "$output")" = "abcdefghijklmnopqrstuvw… · abcdefghijklmnopqrstuvw…" ]
}

@test "ignores an invalid COLUMNS value" {
    COLUMNS=abc line "$FULL"
    [ "$(plain "$output")" = "chezmoi · Claude Opus · ctx ██░░░ 42% · ai 1.2k" ]
}

@test "invalid JSON fails with exit 2 and a message" {
    run --separate-stderr bash "$STATUSLINE" <<<'{bad'
    [ "$status" -eq 2 ]
    [ -z "$output" ]
    [ "$stderr" = "statusline: invalid JSON on stdin." ]
}

@test "missing jq fails with exit 1 and a message" {
    local bin="${BATS_TEST_TMPDIR}/nojq"
    mkdir -p "$bin"
    run --separate-stderr env PATH="$bin" "$BASH" "$STATUSLINE" <<<'{}'
    [ "$status" -eq 1 ]
    [ "$stderr" = "statusline: jq is missing." ]
}

@test "strips terminal control sequences from untrusted text" {
    line '{"cwd":"/x/pro\u001b]52;c;ZXZpbA==\u0007ject\u001b[2J","model":{"display_name":"mo\u009b2Jdel\u007f\u0001"},"ai_used":"1\u001b[31mk"}'
    [ "$(plain "$output")" = "project · model · ai 1k" ]
    local stripped
    stripped=$(printf '%s' "$output" | sed -E $'s/\x1b\\[[0-9;]*m//g')
    [[ $stripped != *$'\e'* ]]
    [[ $stripped != *52* && $stripped != *ZXZpbA* && $stripped != *'[2J'* ]]
}

@test "keeps block characters and punctuation" {
    line '{"cwd":"/x/a-b_c.d","model":{"display_name":"Opus (4.7)"}}'
    [ "$(plain "$output")" = "a-b_c.d · Opus (4.7)" ]
}
