#!/usr/bin/env bash
# PreToolUse hook for Copilot CLI. It denies the commands and the file paths
# that the Claude Code deny list blocks.
#
# Copilot CLI runs in allow-all mode, thus it approves each tool call without a
# prompt. Its own `permissions.deny` setting accepts organization policy only,
# and this account has no such policy. This hook is the deny boundary instead.
# A deny from a preToolUse hook stops the call also in allow-all mode.
#
# The hook prints a JSON decision on stdout and exits 0. Silence approves, and a
# non-zero exit denies. Every failure path thus exits non-zero, because an
# approval on a broken hook removes the boundary without a sign.
#
# Bash regular expressions do the matching. `grep -P` is not available in the
# login bash that Copilot starts, and its usage error exits non-zero, which
# would read as "no match" and approve the call.
set -uo pipefail
# macOS volumes are case-insensitive, thus ".ENV" and ".SSH" name the real files.
shopt -s nocasematch

command -v jq >/dev/null 2>&1 || {
    printf 'permission-guard: jq is missing, thus the deny list cannot run.\n' >&2
    exit 1
}

payload=$(cat)
tool=$(printf '%s' "$payload" | jq -r '.tool_name // empty') || exit 1
[[ -n ${tool} ]] || exit 0

deny() {
    jq -n --arg reason "$1" \
        '{permissionDecision: "deny", permissionDecisionReason: $reason}'
    exit 0
}

# Denied by name, whatever the arguments are.
readonly DENIED_NAMES='sudo|su|doas|pkexec|runas|mkfs|mkfs\.[[:alnum:]]+|shred|aws|gcloud|az|gsutil|pulumi|kubectl|helm|launchctl|systemctl|service|crontab|at|chown|visudo|passwd'

# Every other subcommand of terraform is denied, because it reads or writes state.
readonly TERRAFORM_ALLOWED='fmt|init|providers|show|test|validate|version'
readonly PROTECTED_BRANCHES='main|master'

check_command() {
    local segment=$1 name rest

    read -r name rest <<<"$segment"
    [[ -n ${name} ]] || return 0
    name=${name##*/}

    # A nested shell can run a command or script that this guard cannot inspect.
    if [[ ${name} =~ ^(bash|sh|zsh|dash|ksh|csh|tcsh|fish|ash)$ ]]; then
        deny "Blocked: \"${name}\" hides the command from the deny list."
    fi

    # These wrappers run the next word as a command. Fail closed on flags that
    # can consume another word, then inspect the remaining command.
    if [[ ${name} =~ ^(env|command|exec|nohup|builtin|nice|time)$ ]]; then
        local word inner=
        for word in ${rest}; do
            if [[ -z ${inner} && ${word} == -* ]]; then
                [[ ${name} == command && ${word} =~ ^-[vV]+$ ]] && return 0
                deny "Blocked: \"${name} ${word}\" can hide the command from the deny list."
            fi
            [[ -z ${inner} && ${word} == *=* ]] && continue
            inner+="${word} "
        done
        check_command "${inner}"
        return 0
    fi

    if [[ ${name} =~ ^(${DENIED_NAMES})$ ]]; then
        deny "Blocked: \"${name}\" is on the deny list. Run it yourself if you need it."
    fi

    if [[ ${name} == terraform && ! ${rest} =~ ^(${TERRAFORM_ALLOWED})([[:space:]]|$) ]]; then
        deny 'Blocked: this terraform subcommand reads or changes state. Only fmt, init, providers, show, test, validate and version are allowed.'
    fi

    if [[ ${name} == git && ${rest} =~ ^push([[:space:]]|$) ]] &&
        [[ ${rest} =~ (^|[[:space:]:])(${PROTECTED_BRANCHES})([[:space:]]|:|$) ]]; then
        deny 'Blocked: this pushes to main or master. Push a feature branch, then open a pull request.'
    fi

    if [[ ${name} == rm && ${rest} =~ (^|[[:space:]])(-[[:alnum:]]+[[:space:]]+)*(/|~|\$HOME|\$\{HOME\}|/Users|\.\.)([[:space:]]|/|$) ]]; then
        deny 'Blocked: this rm targets a root, home or parent directory.'
    fi

    if [[ ${segment} =~ diskutil[[:space:]]+eraseDisk ]]; then
        deny 'Blocked: this erases a disk.'
    fi

    if [[ ${segment} =~ dd[[:space:]]+if=/dev/(zero|random|urandom) ]]; then
        deny 'Blocked: this overwrites a device.'
    fi

    if [[ ${segment} =~ chmod[[:space:]]+(-[[:alnum:]]+[[:space:]]+)*777 ]]; then
        deny 'Blocked: chmod 777 makes the target world-writable.'
    fi
}

# Credential files. No tool may read them.
readonly DENIED_READ='(^|/)\.envrc$|(^|/)secrets/|\.(pem|key|p12|pfx|cer|crt)$|(^|/)id_(rsa|dsa|ecdsa|ed25519)$|(^|/)\.ssh/|(^|/)\.aws/(credentials|config)$|(^|/)\.config/gcloud/|(^|/)\.kube/config$|(^|/)vault-token$|(^|/)\.netrc$|(^|/)\.npmrc$|(^|/)\.pypirc$'

# Credential directories. A write there redirects a credential.
readonly DENIED_WRITE='(^|/)\.ssh/|(^|/)\.aws/|(^|/)\.kube/'

# A sample file carries no secret, thus it stays readable.
readonly ENV_SAMPLE='\.(example|sample|template|dist)$'

is_secret_path() {
    local path=$1
    [[ ${path} =~ ${DENIED_READ} ]] && return 0
    [[ ${path} =~ (^|/)\.env($|\.) && ! ${path} =~ ${ENV_SAMPLE} ]] && return 0
    return 1
}

tool_path() {
    printf '%s' "$payload" | jq -r '.tool_input.path // empty'
}

case ${tool} in
Bash)
    command=$(printf '%s' "$payload" | jq -r '.tool_input.command // empty') || exit 1
    [[ -n ${command} ]] || exit 0

    # Split on the shell operators, thus a denied command is caught also when it
    # follows another command on the same line or hides in a substitution.
    while IFS= read -r segment; do
        segment=${segment#"${segment%%[![:space:]]*}"}
        [[ -n ${segment} ]] || continue
        check_command "$segment"
    done < <(printf '%s\n' "$command" | sed -E 's/\$\(|[;|&(){}`]/\n/g')

    # A word that has the shape of a protected path is denied, whether the file
    # exists or not. This is a word scan, not a shell parser.
    while IFS= read -r word; do
        [[ -n ${word} ]] || continue
        if is_secret_path "$word"; then
            deny "Blocked: \"${word}\" can hold a credential."
        fi
    done < <(printf '%s\n' "$command" | sed -E "s/[[:space:]\"'<>=,;|&()]+/\n/g")
    ;;
Read)
    path=$(tool_path) || exit 1
    [[ -n ${path} ]] || exit 0
    if is_secret_path "$path"; then
        deny "Blocked: \"${path}\" can hold a credential."
    fi
    ;;
Write | Edit)
    # Edit can carry an apply_patch body as a string instead of an object.
    if [[ $(printf '%s' "$payload" | jq -r '.tool_input | type') == string ]]; then
        paths=$(printf '%s' "$payload" | jq -r '.tool_input' |
            sed -nE 's/^\*\*\* (Add File|Update File|Delete File|Move to): *(.*[^ ].*)$/\2/p') || exit 1
    else
        paths=$(tool_path) || exit 1
    fi
    if [[ -z ${paths} ]]; then
        [[ $(printf '%s' "$payload" | jq -r '.tool_input | type') == string ]] &&
            deny 'Blocked: this patch names no file path that the guard can check.'
        exit 0
    fi
    while IFS= read -r path; do
        if [[ ${path} =~ ${DENIED_WRITE} ]]; then
            deny "Blocked: \"${path}\" holds credential configuration."
        fi
        if is_secret_path "$path"; then
            deny "Blocked: \"${path}\" can hold a credential."
        fi
    done <<<"$paths"
    ;;
esac

exit 0
