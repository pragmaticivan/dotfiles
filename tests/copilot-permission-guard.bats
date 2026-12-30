#!/usr/bin/env bats

setup() {
    export GUARD="${BATS_TEST_DIRNAME}/../home/dot_copilot/hooks/executable_permission-guard.sh"
}

verdict() {
    local tool=$1 field=$2 value=$3 out
    out=$(jq -n --arg t "$tool" --arg f "$field" --arg v "$value" \
        '{tool_name:$t, tool_input:{($f):$v}}' | bash "$GUARD") || {
        printf 'error'
        return
    }
    if printf '%s' "$out" | grep -q '"deny"'; then printf 'deny'; else printf 'allow'; fi
}

expect() {
    local want=$1 tool=$2 field=$3
    shift 3
    local value failures=""
    for value in "$@"; do
        local got
        got=$(verdict "$tool" "$field" "$value")
        [[ ${got} == "${want}" ]] || failures+="  want=${want} got=${got} ${value}"$'\n'
    done
    [[ -z ${failures} ]] || {
        printf '%s' "$failures" >&2
        return 1
    }
}

@test "denies a command that is on the deny list" {
    expect deny Bash command \
        'sudo rm -rf /' 'su - root' 'aws s3 ls' 'gcloud auth list' \
        'kubectl get pods' 'helm upgrade x' 'pulumi up' 'launchctl unload x' \
        'crontab -e' 'chown root file' 'passwd' 'shred -u file' \
        'mkfs.ext4 /dev/sda' '/usr/bin/sudo ls'
}

@test "denies a denied command that follows a shell operator" {
    expect deny Bash command \
        'echo hi && sudo ls' 'echo hi; aws s3 ls' 'x=$(sudo whoami)' \
        'cat f | sudo tee /etc/hosts'
}

@test "denies a terraform subcommand that reads or changes state" {
    expect deny Bash command \
        'terraform apply' 'terraform destroy -auto-approve' 'terraform plan' \
        'terraform state list'
}

@test "allows a read-only terraform subcommand" {
    expect allow Bash command 'terraform fmt' 'terraform validate' 'terraform init'
}

@test "denies a push to main or master" {
    expect deny Bash command \
        'git push origin main' 'git push -f origin master' \
        'git push --force origin main' 'git push origin HEAD:main'
}

@test "allows a push to a feature branch" {
    expect allow Bash command 'git push origin feat/my-branch' 'git push' 'git status'
}

@test "denies an rm that targets a root, home or parent directory" {
    expect deny Bash command \
        'rm -rf /' 'rm -rf ~' 'rm -rf ~/Documents' 'rm -rf /Users/ivan.santos' \
        'rm -rf $HOME/x' 'rm -r ../sibling'
}

@test "allows an rm inside the project or the temporary directory" {
    expect allow Bash command \
        'rm -rf ./build' 'rm -rf node_modules' 'rm /tmp/foo' 'rm -rf /tmp/scratch'
}

@test "denies a command that erases a disk or opens permissions" {
    expect deny Bash command \
        'chmod 777 file' 'chmod -R 777 dir' 'dd if=/dev/zero of=/dev/disk2' \
        'diskutil eraseDisk JHFS+ Blank disk2'
}

@test "allows an everyday command" {
    expect allow Bash command \
        'ls -la' 'npm test' 'make lint' 'docker build .' 'chmod 644 file' \
        'echo sudo is a word'
}

@test "denies a read of a credential file" {
    expect deny Read path \
        '.env' 'app/.env' '.env.production' '.env.local' \
        '/Users/ivan.santos/.envrc' 'config/secrets/token.txt' \
        'certs/server.pem' 'certs/server.key' \
        '/Users/ivan.santos/.ssh/id_rsa' '/Users/ivan.santos/.ssh/config' \
        '/Users/ivan.santos/.aws/credentials' '/Users/ivan.santos/.kube/config' \
        '/Users/ivan.santos/.npmrc' '/Users/ivan.santos/.netrc' \
        '/Users/ivan.santos/.config/gcloud/x.json'
}

@test "allows a read of an ordinary file or a sample environment file" {
    expect allow Read path \
        'README.md' '.env.example' '.env.sample' '.env.template' \
        'src/main.ts' 'docs/environment.md'
}

@test "denies a write to a credential path" {
    expect deny Write path \
        '/Users/ivan.santos/.ssh/config' '/Users/ivan.santos/.aws/credentials' \
        '/Users/ivan.santos/.kube/config' '.env'
}

@test "allows a write to an ordinary file" {
    expect allow Write path 'notes.txt' 'src/main.ts' '.env.example'
}

@test "denies the call when jq is missing" {
    local bin="${BATS_TEST_TMPDIR}/nojq"
    mkdir -p "$bin"
    local tool
    for tool in cat tr sed; do ln -sf "$(command -v "$tool")" "${bin}/${tool}"; done

    run env PATH="$bin" "$BASH" "$GUARD" <<<'{"tool_name":"Bash","tool_input":{"command":"ls"}}'
    [ "$status" -ne 0 ]
    [ -z "$output" ] || [[ ${output} != *'"allow"'* ]]
}

patch_verdict() {
    local body=$1 out
    out=$(jq -n --arg b "$body" '{tool_name:"Edit", tool_input:$b}' | bash "$GUARD") || {
        printf 'error'
        return
    }
    if printf '%s' "$out" | grep -q '"deny"'; then printf 'deny'; else printf 'allow'; fi
}

@test "allows an ordinary apply_patch body" {
    [ "$(patch_verdict $'*** Begin Patch\n*** Update File: src/main.ts\n@@\n-a\n+b\n*** Add File: docs/new.md\n+x\n*** End Patch')" = allow ]
}

@test "denies an apply_patch body that targets a secret path" {
    [ "$(patch_verdict $'*** Begin Patch\n*** Add File: app/.env\n+K=1\n*** End Patch')" = deny ]
    [ "$(patch_verdict $'*** Begin Patch\n*** Update File: /Users/x/.ssh/config\n*** End Patch')" = deny ]
    [ "$(patch_verdict $'*** Begin Patch\n*** Delete File: certs/server.pem\n*** End Patch')" = deny ]
    [ "$(patch_verdict $'*** Begin Patch\n*** Update File: a.txt\n*** Move to: .env.production\n*** End Patch')" = deny ]
}

@test "denies a mixed apply_patch body when any path is secret" {
    [ "$(patch_verdict $'*** Begin Patch\n*** Update File: a.txt\n+x\n*** Add File: .env\n+K=1\n*** End Patch')" = deny ]
}

@test "denies an Edit patch string that has no recognized path" {
    [ "$(patch_verdict $'*** Begin Patch\n*** End Patch')" = deny ]
    [ "$(patch_verdict 'free text')" = deny ]
}

@test "keeps object-shaped Edit input working" {
    expect deny Edit path '.env' '/Users/ivan.santos/.ssh/config'
    expect allow Edit path 'src/main.ts'
}

@test "denies a Bash command that names a protected path" {
    local home_dir="${BATS_TEST_TMPDIR}/home"
    mkdir -p "${home_dir}/.ssh" "${home_dir}/.aws"
    : >"${home_dir}/.ssh/id_rsa"
    : >"${home_dir}/.aws/credentials"
    export HOME="$home_dir"
    expect deny Bash command \
        'cat ~/.ssh/id_rsa' 'cat $HOME/.aws/credentials' "cat ${home_dir}/.ssh/id_rsa" \
        'cat .env' 'cat .ENV' 'cat ./app/.Env.production' 'head ~/.SSH/id_rsa' \
        'cat .ENV.local'
}

@test "allows a Bash command that names a sample env file" {
    expect allow Bash command \
        'cat .env.example' 'cat .env.sample' 'cat .env.template' 'cat .env.dist' \
        'cat .ENV.EXAMPLE' 'ls src'
}

@test "denies a denied command behind a shell interpreter or wrapper" {
    expect deny Bash command \
        "bash -c 'aws s3 ls'" 'sh -c "git push origin main"' "zsh -c 'sudo ls'" \
        'dash -c ls' 'env sudo ls' 'command terraform apply' '/bin/bash -lc "aws s3 ls"' \
        'env FOO=1 aws s3 ls' 'command -p sudo ls' 'bash script.sh' \
        'env -u TOKEN sudo ls' 'nice -n 5 aws s3 ls'
}

@test "allows a plain env and inspected command call" {
    expect allow Bash command 'env' 'command -v git' 'command terraform fmt'
}

@test "matches secret file paths without regard to case" {
    expect deny Read path '.ENV' 'app/.Env.local' '/Users/x/.SSH/config' '/Users/x/.AWS/Credentials' 'cert/SERVER.PEM'
    expect deny Edit path '.ENV' '/Users/x/.SSH/config'
    expect allow Read path '.ENV.EXAMPLE' '.Env.Sample'
}
