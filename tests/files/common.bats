#!/usr/bin/env bats

# bats file_tags=common

@test "[common] configuration files exist" {
    files_exists=(
        "${HOME}/.config/zsh/.zshrc"
        "${HOME}/.config/starship.toml"
        "${HOME}/.config/alacritty/alacritty.toml"
        "${HOME}/.config/atuin/config.toml"
        "${HOME}/.config/bat/config"
        "${HOME}/.config/btop/btop.conf"
        "${HOME}/.config/rex/init.lua"
        "${HOME}/.config/k9s/config.yaml"
        "${HOME}/.config/lazygit/config.yml"
        "${HOME}/.config/mise/config.toml"
        "${HOME}/.config/nvim/init.lua"
        "${HOME}/.config/yazi/yazi.toml"
    )

    for file in "${files_exists[@]}"; do
        echo "Checking for existence of ${file}"
        [ -f "${file}" ]
    done
}

@test "[common] configuration directories exist" {
    directories_exists=(
        "${HOME}/.config/alacritty"
        "${HOME}/.config/atuin"
        "${HOME}/.config/bat"
        "${HOME}/.config/btop"
        "${HOME}/.config/rex"
        "${HOME}/.config/k9s"
        "${HOME}/.config/lazygit"
        "${HOME}/.config/mise"
        "${HOME}/.config/nvim"
        "${HOME}/.config/yazi"
        "${HOME}/.config/zsh"
    )

    for directory in "${directories_exists[@]}"; do
        echo "Checking for existence of directory ${directory}"
        [ -d "${directory}" ]
    done
}

@test "[common] verify git configuration" {
    # Verify git config is valid
    run git config --list
    [ "$status" -eq 0 ]
}

@test "[common] ~/.gitconfig is the only global git config" {
    [ -f "${HOME}/.gitconfig" ]

    # Git reads ~/.config/git/config too, and ~/.gitconfig wins on each shared
    # key. A second file hides the effective value, so it must not come back.
    [ ! -f "${HOME}/.config/git/config" ]
    [ ! -f "${HOME}/.config/git/ignore" ]

    for key in user.email user.name user.signingKey commit.gpgSign core.excludesFile; do
        echo "Checking ${key}"
        run git config --get "${key}"
        [ "$status" -eq 0 ]
        [ -n "$output" ]
    done

    [ "$(git config --get core.excludesFile)" = "~/.gitignore_global" ]
}

@test "[common] commit signatures verify against allowed_signers" {
    signers="${HOME}/.ssh/allowed_signers"

    # The template renders to nothing when ~/.ssh/id_ed25519.pub is absent, and
    # chezmoi writes no file for an empty render. A machine with no signing key
    # cannot sign, and CI is that machine, so skip each assertion that needs a
    # key. `-s` is false for a file that is not there, so this covers the two.
    if [ ! -s "${signers}" ]; then
        skip "no signing key on this machine, so chezmoi writes no allowed_signers"
    fi

    # gpg.ssh.allowedSignersFile must point at the file chezmoi writes, or
    # `git log --show-signature` gives U and cannot name the signer.
    [ "$(git config --get gpg.ssh.allowedSignersFile)" = "~/.ssh/allowed_signers" ]

    # principals, namespaces, key type, key material.
    run awk 'NF != 4 { exit 1 }' "${signers}"
    [ "$status" -eq 0 ]
    grep -q 'namespaces="git"' "${signers}"

    # The commit address must be one of the principals, or git cannot match it.
    grep -qF "$(git config --get user.email)" "${signers}"

    # End to end: the last signed commit must verify as good.
    cd "$(chezmoi source-path)"
    run git log --format=%G? -1
    echo "Signature status: ${output}"
    [ "${output}" = "G" ]
}

@test "[common] chezmoi is on PATH" {
    run command -v chezmoi
    [ "$status" -eq 0 ]
}

@test "[common] verify ssh config" {
    [ -f "${HOME}/.ssh/config" ]
}

@test "[common] claude hooks are executable" {
    hooks=(
        "${HOME}/.claude/hooks/statusline.sh"
        "${HOME}/.claude/hooks/git-push-guard.sh"
    )

    for hook in "${hooks[@]}"; do
        echo "Checking hook ${hook}"
        [ -f "${hook}" ]
        [ -x "${hook}" ]
        run bash -n "${hook}"
        [ "$status" -eq 0 ]
    done
}

@test "[common] pixoo hook follows the pixooEnabled option" {
    # The Pixoo 64 alert is opt-in. The script and the hook entries must both
    # appear only when the option is on.
    hook="${HOME}/.claude/hooks/pixoo-notify.py"
    enabled="$(chezmoi execute-template '{{ if and (hasKey . "pixooEnabled") .pixooEnabled }}yes{{ else }}no{{ end }}')"
    echo "pixooEnabled=${enabled}"

    if [ "${enabled}" = "yes" ]; then
        [ -f "${hook}" ]
        [ -x "${hook}" ]
        run python3 -c "import ast,sys; ast.parse(open(sys.argv[1]).read())" "${hook}"
        [ "$status" -eq 0 ]
        grep -q "pixoo-notify.py" "${HOME}/.claude/settings.json"
    else
        [ ! -e "${hook}" ]
        ! grep -q "pixoo-notify" "${HOME}/.claude/settings.json"
    fi
}

@test "[common] STE rule reaches every agent" {
    # Standing instructions carry the card. No hook repeats it on each prompt.
    [ ! -e "${HOME}/.claude/hooks/ste-mode.sh" ]
    ! grep -q "ste-mode" "${HOME}/.claude/settings.json"

    for doc in "${HOME}/.claude/CLAUDE.md" "${HOME}/.copilot/copilot-instructions.md" \
        "${HOME}/.cursor/plugins/local/dotfiles/rules/global.mdc"; do
        echo "Checking ${doc}"
        grep -q "STE MODE" "${doc}"
        grep -q "simplified-technical-english" "${doc}"
    done

    # The dictionaries do the work of the deleted checker, so grep must find them.
    skill="${HOME}/.agents/skills/simplified-technical-english"
    for dictionary in dictionary-approved dictionary-unapproved; do
        [ -f "${skill}/references/${dictionary}.md" ]
    done
    grep -qi "^ensure " "${skill}/references/dictionary-unapproved.md"

    # No python. The skill is judgment plus a lookup.
    [ ! -d "${skill}/scripts" ]

    [ -e "${HOME}/.claude/skills/simplified-technical-english" ]
    [ -e "${HOME}/.cursor/skills/simplified-technical-english" ]
}

@test "[common] the STE card stays small" {
    # The card is the text from "STE MODE" to the next heading of CLAUDE.md.
    card="${BATS_TEST_TMPDIR}/card.txt"
    awk '/^STE MODE/{f=1} f && /^## /{exit} f' \
        "${HOME}/.claude/CLAUDE.md" >"${card}"

    # The card is in the standing context of every session, so each word costs
    # tokens. It holds the scope and the rules of the most value. The 53 rules
    # and the dictionary belong in the skill.
    words=$(wc -w <"${card}")
    echo "Card is ${words} words (limit 200)"
    [ "${words}" -ge 50 ]
    [ "${words}" -le 200 ]
}

@test "[common] agent skills are individually symlinked" {
    [ -d "${HOME}/.agents/skills" ]

    for parent in "${HOME}/.claude/skills" "${HOME}/.cursor/skills"; do
        echo "Checking skills directory ${parent}"
        [ -d "${parent}" ]
        [ ! -L "${parent}" ]

        link_count=0
        shopt -s nullglob
        for entry in "${parent}"/*; do
            [ -L "${entry}" ] || continue
            [ -e "${entry}" ]
            link_count=$((link_count + 1))
        done
        shopt -u nullglob

        echo "Found ${link_count} skill symlinks in ${parent}"
        [ "${link_count}" -gt 0 ]
    done
}

@test "[common] rex accepts the vendored skill stub" {
    # Rex compares the file with the stub its own version writes. chezmoi pins a
    # copy, thus an edit to it makes Rex report "foreign" and stop warning that
    # the stub went stale. Keep the copy byte-exact with "rex skill show".
    if ! command -v rex >/dev/null 2>&1; then
        skip "rex is not installed on this machine"
    fi

    run rex skill status
    [ "$status" -eq 0 ]
    echo "${output}"
    [[ "${output}" != *foreign* ]]
}

@test "[common] rex config loads with no error" {
    if ! command -v rex >/dev/null 2>&1; then
        skip "rex is not installed on this machine"
    fi

    run rex config check
    [ "$status" -eq 0 ]
    echo "${output}"
    [[ "${output}" != *error* ]]
    [[ "${output}" != *warning* ]]
    # A missing file also reports no error, thus assert that the bindings loaded.
    [[ "${output}" != *"bindings: 0"* ]]
}
