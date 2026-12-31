#!/bin/sh
# SPDX-FileCopyrightText: 2026 lusoris <lusoris@pm.me>
# SPDX-License-Identifier: EUPL-1.2
#
# Check the CI workflow, then plant one defect at a time in a copy.
#
#   tools/ci/status_test.sh
#
# Exit status: 0 every case behaved as recorded, 1 otherwise. Needs awk.
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
WORKFLOW="$HERE/../../.github/workflows/ci.yml"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

accepted=0
refused=0

# Plant an edit with awk and check the refusal message.
refuses() {
  awk "$3" "$WORKFLOW" > "$WORK/ci.yml"
  if cmp -s "$WORKFLOW" "$WORK/ci.yml"; then
    echo "FAIL $1: the planted edit changed nothing" >&2
    exit 1
  fi
  rc=0
  out="$(sh "$HERE/status.sh" "$WORK/ci.yml" 2>&1)" || rc=$?
  if [ "$rc" -ne 1 ]; then
    printf 'FAIL %s: expected exit 1, got %s\n%s\n' "$1" "$rc" "$out" >&2
    exit 1
  fi
  case "$out" in
    *"$2"*) ;;
    *)
      printf 'FAIL %s: refused without "%s"\n%s\n' "$1" "$2" "$out" >&2
      exit 1
      ;;
  esac
  refused=$((refused + 1))
  echo "ok   $1"
}

sh "$HERE/status.sh" "$WORKFLOW" > /dev/null
accepted=$((accepted + 1))
echo "ok   the CI workflow matches the rule table"

# Renovate keeps a version comment after the pinned sha of a reusable workflow.
awk '{ sub(/commit-policy\.yml@[0-9a-f]+$/, "& # v0.6.9"); print }' "$WORKFLOW" > "$WORK/ci.yml"
if cmp -s "$WORKFLOW" "$WORK/ci.yml"; then
  echo "FAIL version comment: the planted edit changed nothing" >&2
  exit 1
fi
sh "$HERE/status.sh" "$WORK/ci.yml" > /dev/null
accepted=$((accepted + 1))
echo "ok   a version comment after the pinned sha"

# The action pin needs no version comment. Blank lines at the end of jobs are ignored.
awk '/^        uses: re-actors\/alls-green@/ { sub(/ # .*/, "") }
     { print } END { print "" }' "$WORKFLOW" > "$WORK/ci.yml"
sh "$HERE/status.sh" "$WORK/ci.yml" > /dev/null
accepted=$((accepted + 1))
echo "ok   bare action pin and a trailing blank line"

# Move trivy after status.
MOVE_TRIVY="$(cat <<'EOF'
  /^  trivy:$/ { move = 1 }
  /^  status:$/ { move = 0 }
  move { trivy = trivy $0 ORS; next }
  { print }
  END {
    if (trivy == "") exit 1
    if (comment) print "# Scanner"
    printf "%s", trivy
  }
EOF
)"
awk -v comment=1 "$MOVE_TRIVY" "$WORKFLOW" > "$WORK/ci.yml"
sh "$HERE/status.sh" "$WORK/ci.yml" > /dev/null
accepted=$((accepted + 1))
echo "ok   a comment in column 0 between jobs"

awk '/^    name: Trivy / { print "    name: Trivy ${{ matrix.x }}"; next } { print }' "$WORKFLOW" > "$WORK/ci.yml"
if cmp -s "$WORKFLOW" "$WORK/ci.yml"; then
  echo "FAIL matrix name: the planted edit changed nothing" >&2
  exit 1
fi
sh "$HERE/status.sh" "$WORK/ci.yml" > /dev/null
accepted=$((accepted + 1))
echo "ok   matrix expression after a distinct job name"

LAYOUT="jobs must be the last top-level key and no value may continue in column 0"
WF_LINES="$(awk 'END { print NR }' "$WORKFLOW")"
HIDDEN='
  END {
    print "  hidden:"
    print "    runs-on: ubuntu-26.04"
    print "    steps:"
    print "      - run: echo hidden"
  }'
refuses "job after a flow mapping" "line $((WF_LINES + 2)): $LAYOUT" \
  "$MOVE_TRIVY"' END { print "    env: {A: b,"; print "}" }'"$HIDDEN"
refuses "job after quoted text" "line $((WF_LINES + 3)): $LAYOUT" \
  "$MOVE_TRIVY"' END { print "    env:"; print "      A: \"b"; print "c\"" }'"$HIDDEN"
refuses "second jobs line" "line $((WF_LINES + 1)): $LAYOUT" \
  '{ print } END { print "jobs:" }'
refuses "top-level key after jobs" "line $((WF_LINES + 1)): $LAYOUT" \
  '{ print } END { print "run-name: CI" }'
refuses "document marker after jobs" "line $((WF_LINES + 1)): $LAYOUT" \
  '{ print } END { print "---" }'
refuses "missing jobs line" "line $WF_LINES: $LAYOUT" \
  '!/^jobs:$/'

HEADER="unreadable line before jobs:"
# shellcheck disable=SC2016 # $0 is the awk record.
refuses "indented root" "line 1: $HEADER   name: CI" \
  '/^jobs:$/ { print "  \"jobs\": {}"; print "  x: \"" } !in_jobs { if ($0 != "jobs:") $0 = "  " $0 }
   /^jobs:$/ { in_jobs = 1 } { print }'
refuses "quoted text around the jobs line" "$HEADER   X: \"" \
  '/^jobs:$/ { print "run-name:"; print "  X: \"" } { print } END { print "    \"" }'
refuses "quoted jobs key" "$HEADER \"jobs\":" \
  '/^jobs:$/ { print "\"jobs\":" } { print }'
refuses "jobs key with a blank before the colon" "$HEADER jobs :" \
  '/^jobs:$/ { print "jobs :" } { print }'
refuses "jobs key with a value" "$HEADER jobs: {}" \
  '/^jobs:$/ { print "jobs: {}" } { print }'
refuses "open flow mapping before jobs" "$HEADER run-name: {A: b," \
  '/^jobs:$/ { print "run-name: {A: b," } { print }'
refuses "open flow list before jobs" "$HEADER   X: [a," \
  '/^jobs:$/ { print "run-name:"; print "  X: [a," } { print }'
refuses "quoted list entry before jobs" "$HEADER   - \"" \
  '/^jobs:$/ { print "run-name:"; print "  - \"" } { print }'
refuses "block text before jobs" "$HEADER   X: |" \
  '/^jobs:$/ { print "run-name:"; print "  X: |" } { print }'
refuses "document marker before jobs" "$HEADER ---" \
  '/^jobs:$/ { print "---" } { print }'
WHOLE="set env and defaults in a job, not for the whole workflow:"
refuses "BASH_ENV for the whole workflow" "$WHOLE env:" \
  '/^jobs:$/ { print "env:"; print "  BASH_ENV: tools/ci/skip.sh" } { print }'
refuses "BASH_ENV in a flow mapping" "$WHOLE env: {BASH_ENV: a}" \
  '/^jobs:$/ { print "env: {BASH_ENV: a}" } { print }'
refuses "another shell for the whole workflow" "$WHOLE defaults:" \
  '/^jobs:$/ { print "defaults:"; print "  run:"; print "    shell: true {0}" } { print }'
refuses "env key with a blank before the colon" "$HEADER env :" \
  '/^jobs:$/ { print "env :"; print "  BASH_ENV: a" } { print }'

refuses "job dropped from the needs of status" "job trivy: not needed by the status job" \
  '!/^      - trivy$/'
refuses "job that is not in the rule table" "job stray: no rule in tools/ci/status.sh" \
  '{ sub(/^  trivy:$/, "  stray:"); print }'
refuses "filter put on the workflows job" \
  "job workflows: the workflow does not carry the condition of its rule (always)" \
  '{ print } /^    name: Workflows / { print "    if: github.event_name == \047push\047" }'
JOB="status: the job differs from the rule table"
refuses "status no longer runs always" "$JOB" \
  '{ sub(/^    if: always\(\)$/, "    if: success()"); print }'
refuses "status condition continues on the next line" "$JOB" \
  '{ print } /^    if: always\(\)$/ { print "      && false" }'
refuses "status runs in a container" "$JOB" \
  '{ print } /^  status:$/ { print "    container: ghcr.io/example/image:latest" }'
refuses "status runs on a self-hosted runner" "$JOB" \
  '/^  status:$/ { status = 1 } status { sub(/^    runs-on:.*/, "    runs-on: self-hosted") } { print }'
refuses "status sets BASH_ENV" "$JOB" \
  '{ print } /^  status:$/ { print "    env:"; print "      BASH_ENV: x" }'
refuses "a needed job takes the name of status" "job trivy: only the status job may be called CI success" \
  '{ sub(/^    name: CI success$/, "    name: Other"); sub(/^    name: Trivy .*/, "    name: CI success"); print }'
UNREADABLE="jobs: unreadable line:"
ONE_NAME="job trivy: name must be one line"
refuses "a quoted job name contains CI success" "$UNREADABLE" \
  '{ sub(/^    name: Trivy .*/, "    name: \"Other CI success check\""); print }'
refuses "CI success in a folded job name" "$ONE_NAME" \
  '/^    name: Trivy / { print "    name: >-"; print "      CI success"; next } { print }'
refuses "continued job name" "$ONE_NAME" \
  '/^    name: Trivy / { print "    name: CI"; print "      success"; next } { print }'
refuses "continued job name after a blank" "$ONE_NAME" \
  '/^    name: Trivy / { print "    name: CI"; print ""; print "      success"; next } { print }'
refuses "escaped job name" "$UNREADABLE" \
  '/^    name: Trivy / { print "    name: \"CI \\x73uccess\""; next } { print }'
refuses "folded job name on two lines" "$ONE_NAME" \
  '/^    name: Trivy / { print "    name: >-"; print "      CI"; print "      success"; next } { print }'
refuses "expression as the job name" "$UNREADABLE" \
  '/^    name: Trivy / { print "    name: \044{{ format(\047CI {0}\047, \047success\047) }}"; next } { print }'
refuses "expression after a prefix of CI success" "job trivy: only the status job may be called CI success" \
  '/^    name: Trivy / { print "    name: CI \044{{ matrix.x }}"; next } { print }'
refuses "plain job name contains CI success" "job trivy: only the status job may be called CI success" \
  '{ sub(/^    name: Trivy .*/, "    name: Other CI success check"); print }'
refuses "missing job name" "$ONE_NAME" \
  '{ sub(/^    name: Trivy .*/, "    name:"); print }'
refuses "comment instead of a condition" "job commits: if must be one line" \
  '{ sub(/^    if: github.event_name .*/, "    if: # empty"); print }'
refuses "continued commits condition after a comment" "job commits: if must be one line" \
  '{ print } /^    if: github.event_name == / { print "    # Comment"; print "      && false" }'
refuses "comment inside status" "$JOB" \
  '{ print } /^  status:$/ { print "    # Comment" }'
refuses "blank line inside status" "$JOB" \
  '{ print } /^  status:$/ { print "" }'
refuses "quoted job key" 'jobs: unreadable line:   "stray":' \
  '/^jobs:$/ { print; print "  \"stray\":"; next } { print }'
refuses "job key with a trailing comment" 'jobs: unreadable line:   stray: # extra' \
  '/^jobs:$/ { print; print "  stray: # extra"; next } { print }'
refuses "quoted job-level if" 'jobs: unreadable line:     "if": false' \
  '{ print } /^  trivy:$/ { print "    \"if\": false" }'
refuses "quoted job-level name" "jobs: unreadable line:     'name': Other" \
  '{ sub(/^    name: Trivy .*/, "    \047name\047: Other"); print }'
refuses "job key before the first job" "$UNREADABLE     env:" \
  '{ print } /^jobs:$/ { print "    env: {}" }'
refuses "unknown job key" "$UNREADABLE     extra:" \
  '{ print } /^  trivy:$/ { print "    extra: true" }'
refuses "six spaces before the first job key" "$UNREADABLE       name: Trivy" \
  '/^  trivy:$/,/^  status:$/ { sub(/^    /, "      ") } { print }'
ASCII="only plain ASCII text is read"
TRIVY_LINE="$(awk '/^    name: Trivy / { print NR; exit }' "$WORKFLOW")"
refuses "carriage return in a job name" "line $TRIVY_LINE: $ASCII" \
  '/^    name: Trivy / { printf "    name: Trivy\015    continue-on-error: true\n"; next } { print }'
refuses "carriage return in a comment" "line $TRIVY_LINE: $ASCII" \
  '/^    name: Trivy / { printf "    # x\015    continue-on-error: true\n" } { print }'
refuses "U+0085 in a job name" "line $TRIVY_LINE: $ASCII" \
  '/^    name: Trivy / { printf "    name: Trivy\302\205    continue-on-error: true\n"; next } { print }'
refuses "U+2028 in a comment" "line $TRIVY_LINE: $ASCII" \
  '/^    name: Trivy / { printf "    # x\342\200\250    continue-on-error: true\n" } { print }'
refuses "tab in a job name" "line $TRIVY_LINE: $ASCII" \
  '/^    name: Trivy / { printf "    name: Trivy\011scan\n"; next } { print }'
refuses "tab before a job key" "$ASCII" \
  '{ print } /^  trivy:$/ { print "\tenv: {}" }'
refuses "tab after indentation spaces" "$ASCII" \
  '{ sub(/^      contents: read$/, "      \tcontents: read"); print }'
refuses "one space before a job key" "$UNREADABLE  env:" \
  '{ print } /^  trivy:$/ { print " env: {}" }'
refuses "three spaces before a job key" "$UNREADABLE    env:" \
  '{ print } /^  trivy:$/ { print "   env: {}" }'
refuses "no space after a key colon" "$UNREADABLE     env:{}" \
  '{ print } /^  trivy:$/ { print "    env:{}" }'
refuses "commits condition differs from the rule table" \
  "job commits: the workflow does not carry the condition of its rule (commits)" \
  '/^    if: github.event_name == / { print "    if: github.event_name == \047pull_request\047"; next } { print }'
refuses "draft step dropped from the semgrep job" \
  'job semgrep: the first step is not "Stop on a draft pull request"' \
  '/^  semgrep:$/ { in_job = 1 } /^  [a-z-]+:$/ && !/^  semgrep:$/ { in_job = 0 }
   in_job && /^      - (name: Stop on a draft pull request|\*stop-draft)$/ { skip = 1; next }
   skip && /^      - / { skip = 0 } !skip { print }'
# The jobs share the step through the YAML anchor &stop-draft: an alias reads the anchor's name.
refuses "anchored draft step names another step" \
  'job semgrep: the first step is not "Stop on a draft pull request"' \
  '/^      - &stop-draft/ { anchored = 1; print; next }
   anchored { sub(/name: Stop on a draft pull request/, "name: Stop early"); anchored = 0 }
   { print }'
refuses "reusable workflow ref is a tag" \
  'job commits: the first step is not "Stop on a draft pull request"' \
  '{ sub(/@2bf15d49f0eca695707a999808bccd988e2160e1/, "@v0.6.8"); print }'
refuses "reusable workflow is another file" \
  'job commits: the first step is not "Stop on a draft pull request"' \
  '{ sub(/commit-policy\.yml@/, "release-please-app.yml@"); print }'
refuses "reusable workflow is from another owner" \
  'job commits: the first step is not "Stop on a draft pull request"' \
  '{ sub(/lusoris\/SnatchArr\//, "someone/SnatchArr/"); print }'
refuses "reusable workflow ref is a short sha" \
  'job commits: the first step is not "Stop on a draft pull request"' \
  '{ sub(/@2bf15d49f0eca695707a999808bccd988e2160e1/, "@2bf15d49"); print }'

refuses "continue-on-error on a needed job" \
  "job trivy: continue-on-error hides its failure from the status job" \
  '{ print } /^  trivy:$/ { print "    continue-on-error: true" }'
refuses "escaped continue-on-error" "$UNREADABLE" \
  '{ print } /^  trivy:$/ { print "    \"continue\\u002don-error\": true" }'
refuses "explicit continue-on-error key" "$UNREADABLE     ? continue-on-error" \
  '{ print } /^  trivy:$/ { print "    ? continue-on-error"; print "    : true" }'
refuses "tagged continue-on-error" "$UNREADABLE     !!str" \
  '{ print } /^  trivy:$/ { print "    !!str continue-on-error: true" }'
refuses "anchored continue-on-error" "$UNREADABLE     &k" \
  '{ print } /^  trivy:$/ { print "    &k continue-on-error: true" }'
refuses "merged continue-on-error" "$UNREADABLE     <<" \
  '{ print } /^  trivy:$/ { print "    <<: {continue-on-error: true}" }'
refuses "quoted merge key" "$UNREADABLE     \"<<\"" \
  '{ print } /^  trivy:$/ { print "    \"<<\": {continue-on-error: true}" }'
refuses "quoted continue-on-error on the status job" \
  "$JOB" \
  '{ print } /^  status:$/ { print "    \"continue-on-error\": true" }'
refuses "commits missing in allowed-skips" "$JOB" \
  '!/\047commits,\047/'
refuses "commits listed twice in allowed-skips" "$JOB" \
  '/\047commits,\047/ { print } { print }'
refuses "workflows added to allowed-skips" "$JOB" \
  '{ print } /\047commits,\047/ { print "            \044{{ !(github.event_name == \047push\047) && \047workflows,\047 || \047\047 }}" }'
refuses "unknown job in allowed-skips" "$JOB" \
  '{ print } /\047commits,\047/ { print "            \044{{ !(github.event_name == \047push\047) && \047stray,\047 || \047\047 }}" }'
refuses "trap form in allowed-skips" "$JOB" \
  '/\047commits,\047/ { sub(/!\(/, "("); sub(/&& \047commits,\047 \|\| \047\047/, "\\&\\& \047\047 || \047commits,\047") } { print }'
refuses "condition in allowed-skips differs from the job" "$JOB" \
  '/\047commits,\047/ { sub(/!= \047Bot\047/, "== \047Bot\047") } { print }'
refuses "other text in allowed-skips" "$JOB" \
  '{ print } /\047commits,\047/ { print "            extra" }'
refuses "job behind a # in allowed-skips" "$JOB" \
  '{ print } /\047commits,\047/ { print "            # trivy," }'
refuses "action pinned to a tag" "$JOB" \
  '{ sub(/re-actors\/alls-green@[0-9a-f]+( *#.*)?$/, "re-actors/alls-green@v1.3.0"); print }'
refuses "literal PIN in place of a commit" "$JOB" \
  '{ sub(/re-actors\/alls-green@.*/, "re-actors/alls-green@PIN"); print }'
refuses "extra step after a comment" "$JOB" \
  '{ print } /&& \047commits,\047/ { print "    # Another step"; print "      - run: exit 1" }'
refuses "action pinned to a shortened commit" "$JOB" \
  '{ sub(/re-actors\/alls-green@[0-9a-f]+/, "re-actors/alls-green@b5b5b37"); print }'
refuses "action replaced by another" "$JOB" \
  '{ sub(/re-actors\/alls-green@/, "someone/alls-green@"); print }'
refuses "allowed-failures: trivy added" "$JOB" \
  '{ print } /^          jobs: \$\{\{ toJSON\(needs\) \}\}$/ { print "          allowed-failures: trivy" }'
refuses "jobs: line removed" "$JOB" \
  '!/^          jobs: /'
refuses "extra step before the action" "$JOB" \
  '/^  status:$/ { in_status = 1 } in_status && /^    steps:$/ { print; print "      - *checkout"; next } { print }'

STEP="job trivy: continue-on-error hides a failed step from the job"
STEP_LINE="job trivy: unreadable step line:"
export PLANT
# Put PLANT behind the first step of the trivy job, or behind the last one.
# shellcheck disable=SC2016 # an awk program: $0 is the awk record.
FIRST_STEP='{ print } /^  trivy:$/ { trivy = 1 }
  trivy && /^      - \*stop-draft$/ { print ENVIRON["PLANT"]; trivy = 0 }'
# shellcheck disable=SC2016 # an awk program: $0 is the awk record.
LAST_STEP='/^  trivy:$/ { trivy = 1; print; next }
  trivy && /^(  [A-Za-z0-9_-]+:|  #.*)$/ { print ENVIRON["PLANT"]; trivy = 0 }
  { print }'

PLANT='      - run: exit 1
        continue-on-error: true' refuses "step with continue-on-error" "$STEP" "$FIRST_STEP"
PLANT='      - continue-on-error: true
        run: exit 1' refuses "continue-on-error as the first step key" "$STEP" "$FIRST_STEP"
PLANT='      - run: exit 1
        continue-on-error: true' refuses "last step with continue-on-error" "$STEP" "$LAST_STEP"
# shellcheck disable=SC2016 # a workflow expression
PLANT='      - run: exit 1
        continue-on-error: ${{ always() }}' refuses "continue-on-error from an expression" "$STEP" "$FIRST_STEP"
PLANT='      - run: exit 1
        continue-on-error:
          true' refuses "continue-on-error with its value on the next line" "$STEP" "$FIRST_STEP"
PLANT='      - run: |
          echo text
        continue-on-error: true' refuses "continue-on-error behind a run block" "$STEP" "$FIRST_STEP"
PLANT='      - &hidden
        run: exit 1
        continue-on-error: true' refuses "anchored step with continue-on-error" "$STEP" "$FIRST_STEP"
PLANT='      - run: exit 1
        "continue-on-error": true' refuses "quoted step key" "$STEP_LINE" "$FIRST_STEP"
PLANT='      - "continue-on-error": true
        run: exit 1' refuses "quoted first step key" "$STEP_LINE" "$FIRST_STEP"
PLANT='      - run: exit 1
        "continue\u002don-error": true' refuses "escaped step key" "$STEP_LINE" "$FIRST_STEP"
PLANT='      - run: exit 1
        ? continue-on-error
        : true' refuses "explicit step key" "$STEP_LINE" "$FIRST_STEP"
PLANT='      - run: exit 1
        !!str continue-on-error: true' refuses "tagged step key" "$STEP_LINE" "$FIRST_STEP"
PLANT='      - run: exit 1
        &k continue-on-error: true' refuses "anchored step key" "$STEP_LINE" "$FIRST_STEP"
PLANT='      - run: exit 1
        continue-on-error : true' refuses "step key with a blank before the colon" "$STEP_LINE" "$FIRST_STEP"
PLANT='      - run: exit 1
        <<: {continue-on-error: true}' refuses "merged step key" "$STEP_LINE" "$FIRST_STEP"
PLANT='      - {run: exit 1, continue-on-error: true}' \
  refuses "step as a flow mapping" "$STEP_LINE" "$FIRST_STEP"
PLANT='      -   run: exit 1
          continue-on-error: true' refuses "step keys at column 10" "$STEP_LINE" "$FIRST_STEP"
PLANT='      - &hidden
          run: exit 1
          continue-on-error: true' refuses "keys at column 10 behind an anchor" "$STEP_LINE" "$FIRST_STEP"
PLANT='      -
        run: exit 1
        continue-on-error: true' refuses "dash alone on its line" "$STEP_LINE" "$FIRST_STEP"
PLANT='        - run: exit 1
          continue-on-error: true' refuses "step list at column 8" "$STEP_LINE" "$FIRST_STEP"
PLANT='      - run: exit 0
        run: exit 1' refuses "step key twice" "$STEP_LINE" "$FIRST_STEP"
PLANT='      - run: exit 1
        env: &hidden {run: exit 1, continue-on-error: true}
      - *hidden' refuses "alias of a mapping that is no step" "$STEP_LINE" "$FIRST_STEP"
ANCHOR_LINE="job trivy: the name of a step anchor may not stand again:"
PLANT='      - &hidden
        run: exit 0
      - run: exit 0
        env: &hidden {run: exit 1, continue-on-error: true}
      - *hidden' refuses "step anchor given to a mapping" "$ANCHOR_LINE         env: &hidden {run" "$FIRST_STEP"
refuses "step anchor given to the env of a job" "$ANCHOR_LINE     env: &stop-draft" \
  '{ print } /^  trivy:$/ { print "    env: &stop-draft"; print "      A: b" }'
refuses "step anchor given to an entry of runs-on" "$ANCHOR_LINE       - &stop-draft" \
  '{ print } /^  trivy:$/ { print "    runs-on:"; print "      - &stop-draft"; print "        ubuntu-26.04" }'
refuses "steps as a flow list" "$STEP_LINE     steps: [{run: exit 1, continue-on-error: true}]" \
  '/^  trivy:$/ { trivy = 1 } /^  [^ ]/ && !/^  trivy:$/ { trivy = 0 }
   trivy && /^    steps:$/ { print "    steps: [{run: exit 1, continue-on-error: true}]"; next }
   trivy && /^      / { next } { print }'

# Some parsers let a quoted or bracketed value go on in any column. Its next line then passes
# for a job or a job key, and the step key after it for text outside the steps.
VALUE_LINE="jobs: quoted or bracketed value not read to its end:"
PLANT='      - run: exit 1
        name: "a
    env: b"
        continue-on-error: true' refuses "open double quote in a step" "$VALUE_LINE         name: \"a" "$FIRST_STEP"
PLANT="      - run: exit 1
        name: 'it''s a
    env: b'
        continue-on-error: true" refuses "open single quote in a step" "$VALUE_LINE         name: 'it''s a" "$FIRST_STEP"
PLANT='      - run: exit 1
        env: {A: b,
    env: c}
        continue-on-error: true' refuses "open bracket in a step" "$VALUE_LINE         env: {A: b," "$FIRST_STEP"
PLANT='      - run: exit 1
        env: {A: "}", B: [c],
    env: d}
        continue-on-error: true' refuses "open bracket behind closed values" "$VALUE_LINE         env: {A: \"}\"" "$FIRST_STEP"
PLANT='      - run: exit 1
        env: {A: [b]
    env: c}
        continue-on-error: true' refuses "open bracket behind an inner one" "$VALUE_LINE         env: {A: [b]" "$FIRST_STEP"
PLANT='      - run: exit 1
        env: {A: b #}
    env: c}
        continue-on-error: true' refuses "bracket closed only in a comment" "$VALUE_LINE         env: {A: b #}" "$FIRST_STEP"
PLANT='      - run: exit 1
        env: {A: b,#}
    env: c}
        continue-on-error: true' refuses "bracket closed only in a comment behind a comma" "$VALUE_LINE         env: {A: b,#}" "$FIRST_STEP"
PLANT='      - run: exit 1
        env: [#]
    env: c}
        continue-on-error: true' refuses "bracket closed only in a comment behind the opening bracket" "$VALUE_LINE         env: [#]" "$FIRST_STEP"
PLANT='      - run: exit 1
        env: {A: "x",#}
    env: c}
        continue-on-error: true' refuses "bracket closed only in a comment behind a quoted text" "$VALUE_LINE         env: {A: \"x\",#}" "$FIRST_STEP"
PLANT='      - run: exit 1
        env: {A: [!<]> b}
    env: c}
        continue-on-error: true' refuses "bracket closed only in a tag" "$VALUE_LINE         env: {A: [!<]> b}" "$FIRST_STEP"
PLANT='      - run: exit 1
        env: [a"[", b]
    env: c]
        continue-on-error: true' refuses "bracket opened inside a plain text with quotes" "$VALUE_LINE         env: [a\"[\", b]" "$FIRST_STEP"
PLANT='      - run: exit 1
        env: {A: "} #"
    env: c}
        continue-on-error: true' refuses "bracket closed only in a quoted text" "$VALUE_LINE         env: {A: \"} #\"" "$FIRST_STEP"
PLANT='      - run: exit 1
        with:
          - !!str "a
    env: b"
        continue-on-error: true' refuses "open quote behind dash and tag" "$VALUE_LINE           - !!str \"a" "$FIRST_STEP"
PLANT='      - run: exit 1
        with:
          "k": &x "a
    env: b"
        continue-on-error: true' refuses "open quote behind a quoted key and an anchor" "$VALUE_LINE           \"k\": &x \"a" "$FIRST_STEP"
PLANT='      - name: |
          text
        env: "a
    env: b"
        continue-on-error: true' refuses "open quote behind a text block" "$VALUE_LINE         env: \"a" "$FIRST_STEP"
PLANT='      - run: exit 1
        with:
          - |
            text
          - "a
    env: b"
        continue-on-error: true' refuses "open quote behind a text block in a list" "$VALUE_LINE           - \"a" "$FIRST_STEP"

# The column of a "?", a ":" or a "|" on its own does not tell how far its block reaches.
UNREAD_LINE="jobs: unreadable value line:"
PLANT='      - run: exit 1
        env:
          ?
            |-
              A
          : "open
    env: b"
        continue-on-error: true' refuses "question mark on its own line" "$UNREAD_LINE           ?" "$FIRST_STEP"
PLANT='      - run: exit 1
        env:
          ? A
          : B: "open
    env: b"
        continue-on-error: true' refuses "key behind a question mark" "$UNREAD_LINE           ? A" "$FIRST_STEP"
PLANT='      - run: exit 1
        env:
          : B: "open
    env: b"
        continue-on-error: true' refuses "mapping behind a colon" "$UNREAD_LINE           : B: \"open" "$FIRST_STEP"
PLANT='      - run: exit 1
        with:
          -
            |-
              A
          - "open
    env: b"
        continue-on-error: true' refuses "text block below a bare dash" "$UNREAD_LINE             |-" "$FIRST_STEP"
PLANT='      - run: exit 1
        with:
          -
            &x >-
              A
          - "open
    env: b"
        continue-on-error: true' refuses "text block with an anchor below a bare dash" "$UNREAD_LINE             &x >-" "$FIRST_STEP"
PLANT='      - run: exit 1
        with:
          - ? A
          - "open
    env: b"
        continue-on-error: true' refuses "question mark behind a dash" "$UNREAD_LINE           - ? A" "$FIRST_STEP"

# A comment behind an anchor, a tag or a plain value opens no block, so the quote below it counts.
PLANT='      - run: exit 1
        env:
          !!str # y: |
                    "open
    env: b"
        continue-on-error: true' refuses "open quote behind a tag and a comment" "$VALUE_LINE                     \"open" "$FIRST_STEP"
PLANT='      - run: exit 1
        env:
          &x # y: |
                    "open
    env: b"
        continue-on-error: true' refuses "open quote behind an anchor and a comment" "$VALUE_LINE                     \"open" "$FIRST_STEP"
PLANT="      - run: exit 1
        env:
          !!str # y: |
                    'open
    env: b'
        continue-on-error: true" refuses "open single quote behind a tag and a comment" "$VALUE_LINE                     'open" "$FIRST_STEP"
PLANT='      - run: exit 1
        with:
          - a # y: |' refuses "text block in the comment of a plain value" "$UNREAD_LINE           - a # y: |" "$FIRST_STEP"
PLANT='      - run: exit 1
        with:
          k: |x' refuses "text block with unknown marks" "$UNREAD_LINE           k: |x" "$FIRST_STEP"
PLANT='      - run: exit 1
        with:
          k: !<a> |' refuses "text block behind an unknown tag" "$UNREAD_LINE           k: !<a> |" "$FIRST_STEP"
PLANT='      - run: exit 1
        with:
          [a]: |' refuses "text block behind a bracketed key" "$UNREAD_LINE           [a]: |" "$FIRST_STEP"
PLANT='      - run: exit 1
        env: {A: g++}' refuses "sign outside the plain characters" "$VALUE_LINE         env: {A: g++}" "$FIRST_STEP"

# From "jobs:" on, the name of the key is refused in each line but a comment.
WORD_LINE="jobs: continue-on-error may stand only on a comment line:"
PLANT='      - uses: docker://alpine
        with:
          continue-on-error: true' refuses "continue-on-error as an input" "$WORD_LINE           continue-on-error: true" "$FIRST_STEP"
PLANT='      - run: |
          continue-on-error: true' refuses "continue-on-error in a script" "$WORD_LINE           continue-on-error: true" "$FIRST_STEP"
PLANT='      - run: |
          "continue\x2don-error": true' refuses "escape code in a script" \
  "jobs: an escape code can spell a key:           \"continue\\x2don-error\": true" "$FIRST_STEP"
PLANT='      - run: exit 0 # continue-on-error' refuses "continue-on-error behind a command" \
  "$WORD_LINE       - run: exit 0 # continue-on-error" "$FIRST_STEP"

# The name in a comment, and text that looks like a value in a script, are no step key.
PLANT='      - name: Words only
        # continue-on-error: true
        uses: docker://alpine
        with:
          list:
            - |
              text: "open
            - # text: |
              plain
          more: >- # text
            ? {open
      - run: |
          echo "a

          b: [
         last"
      - &build
        name: Named step
        run: make first &&build
        env: &build-env {A: b}
      - *stop-draft' awk "$FIRST_STEP" "$WORKFLOW" > "$WORK/ci.yml"
if cmp -s "$WORKFLOW" "$WORK/ci.yml"; then
  echo "FAIL continue-on-error as text: the planted edit changed nothing" >&2
  exit 1
fi
sh "$HERE/status.sh" "$WORK/ci.yml" > /dev/null
accepted=$((accepted + 1))
echo "ok   continue-on-error as text"

echo "status check: $accepted accepted, $refused refused"
