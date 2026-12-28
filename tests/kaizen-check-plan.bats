#!/usr/bin/env bats

setup() {
    export SCRIPT="${BATS_TEST_DIRNAME}/../home/dot_agents/skills/kaizen-mode/scripts/check-plan.mjs"
    export PLAN="${BATS_TEST_TMPDIR}/plan.md"
}

@test "ignores punctuation inside a multi-backtick code span" {
    printf '%s\n' 'Use ``echo `x`: y`` here.' >"${PLAN}"

    run node "${SCRIPT}" --single "${PLAN}"

    ! printf '%s\n' "${output}" | grep -q 'mid-sentence colon'
}

@test "checks the prose after a multi-backtick code span" {
    printf '%s\n' 'Use ``echo `x`: y``. Bad: prose.' >"${PLAN}"

    run node "${SCRIPT}" --single "${PLAN}"

    printf '%s\n' "${output}" | grep -q 'mid-sentence colon'
}
