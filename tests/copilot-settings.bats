#!/usr/bin/env bats

@test "merge applies the visual profile and keeps unmanaged keys" {
    run bash "${BATS_TEST_DIRNAME}/../home/dot_copilot/modify_settings.json.tmpl" \
        <<<'{"sidebar":{"unmanaged":"keep"},"model":"x"}'
    [ "$status" -eq 0 ]
    expected='{
      "defaultPermissionMode": "allow-all",
      "allowedUrls": ["*"],
      "theme": "github",
      "transparentBackground": false,
      "banner": "never",
      "scrollbar": false,
      "renderMarkdown": true,
      "renderHexColors": true,
      "terminalProgress": true,
      "tabs": {
        "enabled": true,
        "sort": ["copilot", "agents"],
        "hide": ["issues", "pull-requests", "gists"]
      },
      "sidebar": {
        "unmanaged": "keep",
        "enabled": true,
        "showHeaderButtons": false,
        "showCloseButton": false,
        "hoverFocus": false,
        "coloredHints": false,
        "accentActiveSession": false
      },
      "statusLine": {
        "type": "command",
        "command": "~/.copilot/statusline.sh",
        "padding": 0
      },
      "model": "x"
    }'
    jq -e --argjson expected "$expected" '. == $expected' <<<"$output"
}
