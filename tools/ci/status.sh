#!/bin/sh
# SPDX-FileCopyrightText: 2026 lusoris <lusoris@pm.me>
# SPDX-License-Identifier: EUPL-1.2
#
# Holds the CI workflow and its "CI success" job (re-actors/alls-green) to the rule table below.
#
#   tools/ci/status.sh WORKFLOW
#
# Exit status: 0 passed, 1 refused, 2 usage. Needs awk.
set -eu

COMMITS_IF="github.event_name == 'pull_request' && github.event.pull_request.user.type != 'Bot'"

# One job per line with what selects it: "always" or "commits".
RULES='workflows always
secret-scan always
semgrep always
trivy always
commits commits'

DRAFT_STEP='Stop on a draft pull request'

# workflow_jobs FILE: "<job>|<job-level if expression>" per job of the workflow.
workflow_jobs() {
  awk '
    /^jobs:$/ { in_jobs = 1; next }
    in_jobs && /^[^[:space:]#]/ { in_jobs = 0 }
    in_jobs && /^  [A-Za-z0-9_-]+:$/ {
      if (job != "") print job "|" cond
      job = substr($0, 3, length($0) - 3); cond = ""; seen = 0; fold = 0
      next
    }
    in_jobs && fold {
      if ($0 ~ /^      /) {
        line = $0; sub(/^[[:space:]]+/, "", line); sub(/[[:space:]]+$/, "", line)
        cond = (cond == "" ? line : cond " " line)
        next
      }
      fold = 0
    }
    in_jobs && job != "" && !seen && /^    if:[[:space:]]*/ {
      val = $0; sub(/^    if:[[:space:]]*/, "", val); sub(/[[:space:]]+$/, "", val)
      seen = 1
      if (val ~ /^>-?$/) { fold = 1; next }
      cond = val
    }
    END { if (job != "") print job "|" cond }
  ' "$1"
}

# masked_jobs FILE: each job with a job-level continue-on-error. The status job would read such a
# job as a success after it failed. On a single step the key stays allowed.
masked_jobs() {
  awk '
    /^jobs:$/ { in_jobs = 1; next }
    /^[^[:space:]#]/ { in_jobs = 0 }
    in_jobs && /^  [A-Za-z0-9_-]+:$/ { job = substr($0, 3, length($0) - 3); next }
    in_jobs && /^    ["\047]?continue-on-error["\047]?[[:space:]]*:/ { print job }
  ' "$1"
}

# status_needs FILE: the jobs the status job needs, one per line.
status_needs() {
  awk '
    /^  [A-Za-z0-9_-]+:$/ { in_status = ($0 == "  status:"); in_needs = 0; next }
    in_status && /^    needs:$/ { in_needs = 1; next }
    in_needs && /^      - / { print substr($0, 9); next }
    in_needs && /^[[:space:]]*#/ { next }
    { in_needs = 0 }
  ' "$1"
}

# first_steps FILE: "<job>|<name of its first step>" per job of the workflow.
first_steps() {
  awk -v draft_step="$DRAFT_STEP" '
    /^jobs:$/ { in_jobs = 1; next }
    in_jobs && /^  [A-Za-z0-9_-]+:$/ { job = substr($0, 3, length($0) - 3); in_steps = 0; seen = 0; next }
    in_jobs && job != "" && /^    steps:$/ { in_steps = 1; next }
    # SnatchArr'\''s own status check proves the called job starts with that step; pinned full sha only.
    in_jobs && job != "" && /^    uses: / {
      if (/^    uses: lusoris\/SnatchArr\/\.github\/workflows\/commit-policy\.yml@/) {
        ref = substr($0, index($0, "@") + 1); sub(/ +#.*$/, "", ref)
        if (length(ref) == 40 && ref ~ /^[0-9a-f]+$/) print job "|" draft_step
      }
      next
    }
    # A step anchored as &stop-draft names itself on the next line; *stop-draft resolves to that name.
    anchored != "" {
      step = $0
      if (sub(/^        name: /, "", step)) draft = step; else step = "&stop-draft"
      print anchored "|" step; anchored = ""; next
    }
    in_steps && !seen && /^      - / {
      step = $0; sub(/^      - (name: )?/, "", step); seen = 1
      if (step == "&stop-draft") { anchored = job; next }
      if (step == "*stop-draft" && draft != "") step = draft
      print job "|" step
    }
  ' "$1"
}

# status_steps FILE: the steps of the status job, word for word. A # line indented deeper than the
# keys of the job stays, because inside allowed-skips it is text and no comment. A full commit sha
# after the action, with or without a version comment, reads as PIN.
status_steps() {
  awk '
    /^[^[:space:]#]/ { in_status = 0 }
    /^  [A-Za-z0-9_-]+:$/ { in_status = ($0 == "  status:"); in_steps = 0; next }
    /^  #/ || /^    #/ || !in_status { next }
    /^    [^[:space:]]/ { in_steps = ($0 == "    steps:") }
    in_steps && /^        uses: / {
      sub(/ # [^ ]+$/, "")
      if (match($0, /@[0-9a-f]+$/) && RLENGTH == 41) $0 = substr($0, 1, RSTART) "PIN"
      else print "expected a full commit SHA"
    }
    in_steps { print }
  ' "$1"
}

# expected_steps: the steps the rule table stands for. A job may be skipped only when its own
# condition is false, so each conditional job has one line. The form "cond && '' || job" would
# always allow the skip, because an empty string counts as false.
expected_steps() {
  cat <<'EOF'
    steps:
      - name: Check every job result
        uses: re-actors/alls-green@PIN
        with:
          jobs: ${{ toJSON(needs) }}
          allowed-skips: >-
EOF
  while read -r ex_job ex_on; do
    [ "$ex_on" = always ] && continue
    printf "            \${{ !(%s) && '%s,' || '' }}\n" "$(expected_if "$ex_on")" "$ex_job"
  done <<EOF
$RULES
EOF
}

# expected_if ON: the job-level condition a rule stands for.
expected_if() {
  case "$1" in
    always) echo "" ;;
    commits) printf '%s\n' "$COMMITS_IF" ;;
    *)
      printf '%s\n' "$1" | awk -F, '{
        for (i = 1; i <= NF; i++) printf "%s%s", (i > 1 ? " || " : ""), "needs.changes.outputs." $i " == \047true\047"
        print ""
      }'
      ;;
  esac
}

check_workflow() {
  wf_file="$1"
  wf_jobs="$(workflow_jobs "$wf_file")"
  wf_needs="$(status_needs "$wf_file")"
  wf_rc=0
  if ! printf '%s\n' "$wf_jobs" | grep -qx 'status|always()'; then
    echo "status: must run with \"if: always()\"" >&2
    wf_rc=1
  fi
  wf_masked="$(masked_jobs "$wf_file")"
  if [ -n "$wf_masked" ]; then
    printf '%s\n' "$wf_masked" | sed 's/.*/job &: continue-on-error hides its failure from the status job/' >&2
    wf_rc=1
  fi
  wf_got="$(status_steps "$wf_file")"
  wf_want="$(expected_steps)"
  if [ "$wf_got" != "$wf_want" ]; then
    printf 'status: the steps differ from the rule table\nexpected:\n%s\nfound:\n%s\n' "$wf_want" "$wf_got" >&2
    wf_rc=1
  fi
  wf_steps="$(first_steps "$wf_file")"
  while read -r wf_job wf_on; do
    # A draft runs no gate: every gated job stops the draft in its first step.
    case "$wf_on" in
      always | commits)
        if ! printf '%s\n' "$wf_steps" | grep -qxF "$wf_job|$DRAFT_STEP"; then
          echo "job $wf_job: the first step is not \"$DRAFT_STEP\"" >&2
          wf_rc=1
        fi
        ;;
    esac
    wf_want="$(expected_if "$wf_on")"
    if ! printf '%s\n' "$wf_jobs" | grep -qxF "$wf_job|$wf_want"; then
      echo "job $wf_job: the workflow does not carry the condition of its rule ($wf_on)" >&2
      wf_rc=1
    fi
    if ! printf '%s\n' "$wf_needs" | grep -qxF "$wf_job"; then
      echo "job $wf_job: not needed by the status job" >&2
      wf_rc=1
    fi
  done <<EOF
$RULES
EOF
  wf_unknown="$({
    printf '%s\n' "$wf_jobs" | cut -d'|' -f1
    printf '%s\n' "$wf_needs"
  } | sort -u | while read -r wf_job; do
    if [ -n "$wf_job" ] && [ "$wf_job" != status ] && ! printf '%s\n' "$RULES" | grep -q "^$wf_job "; then
      echo "job $wf_job: no rule in tools/ci/status.sh"
    fi
  done)"
  if [ -n "$wf_unknown" ]; then
    printf '%s\n' "$wf_unknown" >&2
    wf_rc=1
  fi
  if [ "$wf_rc" -eq 0 ]; then
    echo "status: $wf_file matches the rule table"
  fi
  return "$wf_rc"
}

if [ "$#" -ne 1 ] || [ -z "$1" ]; then
  echo "usage: ${0##*/} WORKFLOW" >&2
  exit 2
fi
if [ ! -f "$1" ]; then
  echo "error: $1: no such file" >&2
  exit 1
fi
check_workflow "$1"
