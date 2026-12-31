#!/bin/sh
# SPDX-FileCopyrightText: 2026 lusoris <lusoris@pm.me>
# SPDX-License-Identifier: EUPL-1.2
#
# Check the workflow against the rule table and compare the entire "CI success" job.
#
#   tools/ci/status.sh WORKFLOW
#
# Exit status: 0 passed, 1 refused, 2 usage. Needs awk, cat, cut, grep and sort.
set -eu

COMMITS_IF="github.event_name == 'pull_request' && github.event.pull_request.user.type != 'Bot'"

# One job per line with what selects it: "always" or "commits".
RULES='workflows always
secret-scan always
semgrep always
trivy always
commits commits'

DRAFT_STEP='Stop on a draft pull request'

# Print each job and its condition, joined by a pipe.
workflow_jobs() {
  awk '
    /^jobs:$/ { in_jobs = 1; next }
    in_jobs && /^  [A-Za-z0-9_-]+:$/ {
      if (job != "") print job "|" cond
      job = substr($0, 3, length($0) - 3); cond = ""; seen = 0
      next
    }
    in_jobs && job != "" && !seen && /^    if: / {
      cond = $0; sub(/^    if: +/, "", cond); sub(/[[:space:]]+$/, "", cond)
      seen = 1
    }
    END { if (job != "") print job "|" cond }
  ' "$1"
}

# Check job keys and keep the required check name unique.
job_errors() {
  awk '
    BEGIN {
      keys = "name|if|needs|uses|with|secrets|permissions|outputs|env|defaults|strategy|" \
             "runs-on|environment|concurrency|container|services|snapshot|timeout-minutes|steps"
      job_key = "^    (" keys "):( |$)"
      required = "CI success"
    }
    /^jobs:$/ { in_jobs = 1; job = key = ""; next }
    !in_jobs || /^[[:space:]]*(#|$)/ { next }
    /^  [A-Za-z0-9_-]+:$/ { job = substr($0, 3, length($0) - 3); key = ""; next }
    # Nested lines need a parent key. Names and conditions have no children.
    /^     / && key != "" {
      if (key == "name" || key == "if") print "job " job ": " key " must be one line"
      next
    }
    /^    continue-on-error[[:space:]]*:/ {
      print "job " job ": continue-on-error hides its failure from the status job"
      next
    }
    job == "" || $0 !~ job_key { print "jobs: unreadable line: " $0; next }
    { key = $1; sub(/:$/, "", key) }
    key == "name" || key == "if" {
      value = $0; sub(/^    [^:]+: */, "", value)
      if (value ~ /^[[:space:]]*(#|$)/) {
        print "job " job ": " key " must be one line"
        next
      }
    }
    key == "name" {
      if (value !~ /^[A-Za-z0-9]/) { print "jobs: unreadable line: " $0; next }
      if (job == "status") next
      # An expression can complete a literal prefix of the required name.
      pos = index(value, "${{")
      if (index(value, required) || (pos && index(required, substr(value, 1, pos - 1)) == 1))
        print "job " job ": only the status job may be called " required
    }
  ' "$1"
}

# Refuse a quoted or bracketed value unless this rule reads it to its end in its own line.
# Outside quotes only plain characters may stand between brackets, since parsers differ on
# where # opens a comment. Some parsers accept its next line in any column, so it could pass
# for a job or a job key here and take the lines after it out of the step rules. The text of a
# | or > block is skipped. A block must open behind its key or dash, or its base column is
# unknown. A key or value behind a "?" or ":" of its own is refused for the same reason. Before
# a block only dashes, plain anchors and tags and one plain or quoted key may stand, so a
# comment opens no block.
value_errors() {
  awk '
    function quoted(text) {
      if (match(text, /^"([^"\\]|\\.)*"/)) return RLENGTH
      return match(text, /^\047([^\047]|\047\047)*\047/) ? RLENGTH : 0
    }
    # Length of the bracketed value that opens text, or 0 if it is not read to its end here.
    # A quoted text opens only behind "[", "{", "," or ": "; elsewhere a quote may be plain text.
    function bracketed(text,    i, char, size, depth, before) {
      for (i = 1; i <= length(text); i += size) {
        char = substr(text, i, 1); size = 1
        if (char ~ /["\047]/) {
          size = quoted(substr(text, i))
          if (!size || before !~ /([[{,]|: ) *$/) return 0
        } else if (char !~ /[][{} A-Za-z0-9_.,:\/-]/) return 0
        if (char ~ /[[{]/) depth++
        if (char ~ /[]}]/ && --depth == 0) return i
        before = before char
      }
      return 0
    }
    function skip(count) { rest = substr(rest, count + 1); at += count } # Drop count characters.
    # Read past dashes, anchors, tags and one key; base is the column a block must exceed.
    function ends_here(    size, keys, opened) {
      for (keys = 0; keys <= 1; keys++) {
        while (match(rest, /^(-|[&!][A-Za-z0-9_!-]*) +/)) {
          if (rest ~ /^-/) { base = at; opened = 1 }
          skip(RLENGTH)
        }
        if (rest ~ /^#/) return 1
        block = (keys || opened) && rest ~ /^[|>][+-]?( +#.*| *)$/
        if (block) return 1
        if (rest ~ /^([|>]|[?:]( |$))/ || rest ~ /^[&!].*[^A-Za-z0-9_!-]/) { unread = 1; return 0 }
        if (rest ~ /^["\047[{]/) {
          size = rest ~ /^["\047]/ ? quoted(rest) : bracketed(rest)
          if (!size) return 0
          if (substr(rest, size + 1) ~ /^ *(#|$)/) return 1
          if (keys || substr(rest, size + 1) !~ /^ *:( |$)/) return 0
          if (rest ~ /^[[{]/) { unread = 1; return 0 }
          base = at; skip(size)
        } else {
          if (keys || !match(rest, /:( |$)/)) return 1
          if (rest !~ /^[A-Za-z0-9_.\/-]+ *:( |$)/) { unread = 1; return 0 }
          base = at; skip(RSTART - 1)
        }
        match(rest, /^ *: */); skip(RLENGTH)
      }
      return 1
    }
    /^jobs:$/ { in_jobs = 1; next }
    !in_jobs || /^ *$/ { next }
    { match($0, /^ */); at = RLENGTH; rest = substr($0, at + 1) }
    block && at > base { next }
    { block = unread = 0 }
    /^ *#/ { next }
    !ends_here() {
      print "jobs: " (unread ? "unreadable value line: " : "quoted or bracketed value not read to its end: ") $0
    }
  ' "$1"
}

# Read each step key and refuse continue-on-error, which hides a failed step from its job. A
# step key stands at column 8 or behind "      - ". Deeper lines belong to the key above them.
# A second rule does not depend on columns: from "jobs:" on, the name of the key may stand only on
# a comment line. The same holds for an escape code that can spell it.
step_errors() {
  awk '
    function unreadable() { print "job " job ": unreadable step line: " $0 }
    function end_step() { key = ""; split("", seen) }
    /^jobs:$/ { in_jobs = 1; next }
    !in_jobs || /^ *(#|$)/ { next }
    /\\[xuU][0-9A-Fa-f]/ { print "jobs: an escape code can spell a key: " $0 }
    index($0, "continue-on-error") { print "jobs: continue-on-error may stand only on a comment line: " $0 }
    /^  [A-Za-z0-9_-]+:$/ { end_step(); job = substr($0, 3, length($0) - 3); in_steps = 0; next }
    # After an anchor on a step, only another step may set its name again, or an alias could name
    # something else. The text of a script counts too. &&name and a longer name are no such anchor.
    !(in_steps && /^      - &[A-Za-z0-9_-]+$/) {
      for (label in anchors) if ($0 ~ ("(^|[^&])&" label "([^A-Za-z0-9_-]|$)"))
        print "job " job ": the name of a step anchor may not stand again: " $0
    }
    /^    [^ ]/ {
      end_step(); in_steps = ($0 == "    steps:")
      if (/^    steps/ && !in_steps) unreadable()
      next
    }
    !in_steps { next }
    /^         / { if (key == "") unreadable(); next }
    /^      - / { end_step(); in_step = 1 }
    /^      - &[A-Za-z0-9_-]+$/ { anchors[substr($0, 10)] = 1; next }
    /^      - \*[A-Za-z0-9_-]+$/ {
      if (!(substr($0, 10) in anchors)) unreadable()
      in_step = 0
      next
    }
    !in_step || !/^      (- |  )[a-z][a-z-]*:( |$)/ { unreadable(); next }
    {
      line = substr($0, 9); key = substr(line, 1, index(line, ":") - 1)
      if (key in seen) unreadable()
      seen[key] = 1
      if (key == "continue-on-error")
        print "job " job ": continue-on-error hides a failed step from the job"
    }
  ' "$1"
}

# Print each job and its first step, joined by a pipe.
first_steps() {
  awk -v draft_step="$DRAFT_STEP" '
    /^jobs:$/ { in_jobs = 1; next }
    /^#/ { next }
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

# Print the status job with markers for its needs list and full action pin.
# In needs mode print just the job IDs for the rule table.
status_job() {
  awk -v mode="${2:-job}" '
    /^jobs:$/ { in_jobs = 1; next }
    !in_jobs || /^#/ { next }
    /^  [A-Za-z0-9_-]+:$/ { in_status = ($0 == "  status:") }
    !in_status { next }
    in_needs && /^      - [A-Za-z0-9_-]+$/ {
      if (mode == "needs") print substr($0, 9)
      else if (in_needs == 1) print "      - JOBS"
      in_needs = 2
      next
    }
    { in_needs = ($0 == "    needs:") }
    mode == "needs" { next }
    /^[[:space:]]*$/ { blanks = blanks $0 "\n"; next }
    /^        uses: re-actors\/alls-green@/ {
      ref = substr($0, index($0, "@") + 1); sub(/ # [^ ]+$/, "", ref)
      if (length(ref) == 40 && ref ~ /^[0-9a-f]+$/) $0 = substr($0, 1, index($0, "@")) "PIN"
      else invalid = 1
    }
    { printf "%s%s\n", blanks, $0; blanks = "" }
    END { if (invalid) exit 1 }
  ' "$1"
}

# Print the required job. Each conditional job may skip only when its condition is false.
expected_job() {
  cat <<'EOF'
  status:
    name: CI success
    if: always()
    needs:
      - JOBS
    permissions: {}
    runs-on: ubuntu-26.04
    timeout-minutes: 5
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

# Print the job condition for a rule.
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

# Refuse a workflow that holds a byte outside printable ASCII and name the line.
plain_ascii() {
  # Strip the matched bytes before the shell reads them. Grep exits 1 for no match.
  wf_line="$({
    LC_ALL=C grep -an -m 1 -- '[^ -~]' "$1" || [ "$?" -eq 1 ] || echo error
  } | LC_ALL=C cut -d: -f1)"
  case "$wf_line" in
    '') ;;
    error) return 1 ;;
    *)
      printf 'line %s: only plain ASCII text is read\n' "$wf_line" >&2
      return 1
      ;;
  esac
}

# Read the lines before jobs. Only known top-level keys and plain one-line values may stand
# there, so an indented root or a quoted text cannot turn the jobs line into plain text.
# env and defaults reach every job, the status job too: BASH_ENV there runs before its check.
check_header() {
  awk '
    /^jobs:$/ { exit }
    /^ *(#|$)/ { next }
    /^(env|defaults):/ {
      print "line " NR ": set env and defaults in a job, not for the whole workflow: " $0
      bad = 1
      exit
    }
    {
      value = $0
      if (/^[^ ]/) top = ok = sub(/^(name|run-name|on|permissions|concurrency):/, "", value)
      else ok = top && (sub(/^ +[A-Za-z_][A-Za-z0-9_-]*:/, "", value) || sub(/^ +-/, "", value))
      if (ok && value ~ /^( [A-Za-z0-9$].*| \[[A-Za-z0-9_., \/*-]*\])?$/) next
      print "line " NR ": unreadable line before jobs: " $0
      bad = 1
      exit
    }
    END { exit bad }
  ' "$1" >&2
}

# Require one jobs block that runs to the end of the file.
jobs_layout() {
  awk '
    function refuse(line) {
      print "line " line ": jobs must be the last top-level key and no value may continue in column 0"
      exit 1
    }
    !jobs && /^jobs:$/ { jobs = 1; next }
    !jobs || /^($|[ #])/ { next }
    { refuse(NR) }
    END { if (!jobs) refuse(NR + 1) }
  ' "$1" >&2
}

# Compare the status job and check each job against its rule.
check_workflow() {
  wf_file="$1"
  plain_ascii "$wf_file" || return 1
  jobs_layout "$wf_file" || return 1
  check_header "$wf_file" || return 1
  wf_jobs="$(workflow_jobs "$wf_file")"
  wf_needs="$(status_job "$wf_file" needs)"
  wf_rc=0
  wf_errors="$(job_errors "$wf_file" && value_errors "$wf_file" && step_errors "$wf_file")"
  if [ -n "$wf_errors" ]; then
    printf '%s\n' "$wf_errors" >&2
    wf_rc=1
  fi
  wf_want="$(expected_job)"
  if ! wf_got="$(status_job "$wf_file")" || [ "$wf_got" != "$wf_want" ]; then
    printf 'status: the job differs from the rule table\nexpected:\n%s\nfound:\n%s\n' "$wf_want" "$wf_got" >&2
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
