#!/bin/sh
# SPDX-FileCopyrightText: 2026 lusoris <lusoris@pm.me>
# SPDX-License-Identifier: EUPL-1.2
#
# Planted cases for status.sh: the CI workflow against the rule table, unchanged and with
# one defect planted at a time.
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

# refuses NAME NEEDLE AWK_PROGRAM: the workflow with one planted edit must be refused.
refuses() {
  awk "$3" "$WORKFLOW" > "$WORK/ci.yml"
  if cmp -s "$WORKFLOW" "$WORK/ci.yml"; then
    echo "FAIL $1: the planted edit changed nothing" >&2
    exit 1
  fi
  if out="$(sh "$HERE/status.sh" "$WORK/ci.yml" 2>&1)"; then
    printf 'FAIL %s: accepted\n%s\n' "$1" "$out" >&2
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

refuses "job dropped from the needs of status" "job trivy: not needed by the status job" \
  '!/^      - trivy$/'
refuses "job that is not in the rule table" "job stray: no rule in tools/ci/status.sh" \
  '{ sub(/^  trivy:$/, "  stray:"); print }'
refuses "filter put on the workflows job" \
  "job workflows: the workflow does not carry the condition of its rule (always)" \
  '{ print } /^    name: Workflows / { print "    if: github.event_name == \047push\047" }'
refuses "status no longer runs always" 'status: must run with "if: always()"' \
  '{ sub(/^    if: always\(\)$/, "    if: success()"); print }'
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
refuses "quoted continue-on-error on the status job" \
  "job status: continue-on-error hides its failure from the status job" \
  '{ print } /^  status:$/ { print "    \"continue-on-error\": true" }'
STEPS="status: the steps differ from the rule table"
refuses "commits missing in allowed-skips" "$STEPS" \
  '!/\047commits,\047/'
refuses "commits listed twice in allowed-skips" "$STEPS" \
  '/\047commits,\047/ { print } { print }'
refuses "workflows added to allowed-skips" "$STEPS" \
  '{ print } /\047commits,\047/ { print "            \044{{ !(github.event_name == \047push\047) && \047workflows,\047 || \047\047 }}" }'
refuses "unknown job in allowed-skips" "$STEPS" \
  '{ print } /\047commits,\047/ { print "            \044{{ !(github.event_name == \047push\047) && \047stray,\047 || \047\047 }}" }'
refuses "trap form in allowed-skips" "$STEPS" \
  '/\047commits,\047/ { sub(/!\(/, "("); sub(/&& \047commits,\047 \|\| \047\047/, "\\&\\& \047\047 || \047commits,\047") } { print }'
refuses "condition in allowed-skips differs from the job" "$STEPS" \
  '/\047commits,\047/ { sub(/!= \047Bot\047/, "== \047Bot\047") } { print }'
refuses "other text in allowed-skips" "$STEPS" \
  '{ print } /\047commits,\047/ { print "            extra" }'
refuses "job behind a # in allowed-skips" "$STEPS" \
  '{ print } /\047commits,\047/ { print "            # trivy," }'
refuses "action pinned to a tag" "$STEPS" \
  '{ sub(/re-actors\/alls-green@[0-9a-f]+( *#.*)?$/, "re-actors/alls-green@v1.3.0"); print }'
refuses "literal PIN in place of a commit" "$STEPS" \
  '{ sub(/re-actors\/alls-green@.*/, "re-actors/alls-green@PIN"); print }'
refuses "extra step after a comment" "$STEPS" \
  '{ print } /&& \047commits,\047/ { print "    # Another step"; print "      - run: exit 1" }'
refuses "action pinned to a shortened commit" "$STEPS" \
  '{ sub(/re-actors\/alls-green@[0-9a-f]+/, "re-actors/alls-green@b5b5b37"); print }'
refuses "action replaced by another" "$STEPS" \
  '{ sub(/re-actors\/alls-green@/, "someone/alls-green@"); print }'
refuses "allowed-failures: trivy added" "$STEPS" \
  '{ print } /^          jobs: \$\{\{ toJSON\(needs\) \}\}$/ { print "          allowed-failures: trivy" }'
refuses "jobs: line removed" "$STEPS" \
  '!/^          jobs: /'
refuses "extra step before the action" "$STEPS" \
  '/^  status:$/ { in_status = 1 } in_status && /^    steps:$/ { print; print "      - *checkout"; next } { print }'

echo "status check: $accepted accepted, $refused refused"
