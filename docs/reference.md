<!--
SPDX-FileCopyrightText: 2026 lusoris <lusoris@pm.me>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Reference

!!! note "Planned plugin: no plugin code exists yet"

    `plugin-snatcharr` is a planned Jellyfin server plugin. No C# plugin project exists
    in the tree yet. This page documents the current repository layout, file licences,
    and upstream credits.

## Repository layout

No C# plugin project directory, `.csproj`, or `.sln` exists yet. The four `.cs` files
currently in the tree sit under `tools/ci/semgrep/testdata/` and serve only as planted
test fixtures for the C# Semgrep rules.

- **`docs/`**: site pages ([Home](index.md), [Get started](get-started.md),
  [Design](design.md), [Status](status.md) and this reference), `docs/stylesheets/`,
  fonts in `docs/assets/fonts/`, SVG diagrams in `docs/assets/`, and
  append-only local decision records in `docs/adr/`.
- **[`Makefile`][makefile]**: verification entrypoints (`verify-all`,
  `governance-verify`, `ci-scripts-verify`, and `workflows-lint`).
- **[`.semgrep.yml`][semgrep]**: custom C# Semgrep rules for `HttpClient`,
  `TimeProvider`, process spawning, and dynamic assembly loading.
- **`tools/ci/`**: Gitleaks, Semgrep, Trivy, workflow-pin (`actionlint` and `zizmor`),
  and CI status rule-table check scripts alongside their planted test suites.
- **`.github/`**: GitHub Actions workflows (`ci.yml`, `reuse.yml`, `hooks.yml`,
  `release-please.yml`, `prepare-release.yml`, `release.yml`, `build-signed.yml`,
  `pages.yml`), pull request template, and `main` branch ruleset.
- **`.config/`**: commit-message hook and tests, Lefthook and Praetor launchers,
  documentation overrides, archetypes, issue labels, and hashed `reuse` requirements.
- **[`AGENTS.md`][agents]**: canonical agent operating harness; compiles into
  `CLAUDE.md`, `.claude/`, `.codex/`, `.gemini/`, `.agents/`, and `.paperclip/`.
- **[`.standards.yaml`][standards]**: declared Praetor repository profile, branch
  protection settings, text-register inputs, and dated exceptions.
- **[`CONTRIBUTING.md`][contrib]**: HISS and modernized NASA JPL Power-of-10 rules, 3D
  testing discipline, and Conventional Commits guide.
- **[`SECURITY.md`][security]**: supported branches, private vulnerability reporting
  policy, and CI Trivy code-scanning note.
- **[`REUSE.toml`][reuse-toml]**: REUSE licence annotations covering default
  `GPL-3.0-or-later` files, `EUPL-1.2` JSON and stylesheet overrides, and `OFL-1.1` fonts.
- **[`LICENSE`][license]**: root `GPL-3.0-or-later` text; `LICENSES/` holds
  `GPL-3.0-or-later.txt`, `OFL-1.1.txt` and [`EUPL-1.2.txt`][eupl].
- **[`CHANGELOG.md`][changelog]**: release-please changelog, paired with
  `version.txt`, `release-please-config.json`, `.release-please-manifest.json`, and
  `renovate.json`.

### Release flow

Releases run through the pinned workflows and actions in
[`jellysin/release-helper`][release-helper]. Merging a `release-please` pull request
into `main` without an existing tag causes `.github/workflows/release-please.yml` to
dispatch `.github/workflows/prepare-release.yml`, which tags the merge commit, creates
an unpublished draft GitHub Release from [`CHANGELOG.md`][changelog], and dispatches
`.github/workflows/release.yml` on that tag. The release workflow runs
`.github/workflows/ci.yml` on the tag, calls `.github/workflows/build-signed.yml` to
package the source archive and SPDX SBOM, sign the release artifacts with Cosign, and
record build provenance and SBOM attestations, and then verifies the signatures and
attestations before publishing the draft release.

## Licences by file

Every file's licence is declared either in its own SPDX comment header or in
[`REUSE.toml`][reuse-toml]. The `reuse` job in [`.github/workflows/reuse.yml`][rw] runs
`reuse lint` on every pull request so unlicensed files cannot merge.

### `GPL-3.0-or-later`

Covers everything written for `plugin-snatcharr` and all future plugin source code:

- **Default aggregate rule in [`REUSE.toml`][reuse-toml]**: `path = ["**"]` with
  `precedence = "aggregate"` assigns `GPL-3.0-or-later`
  to any file without an overriding header or annotation.
- **Explicit SPDX headers**: `README.md`, `docs/*.md`, `docs/assets/*.svg`,
  [`Makefile`][makefile], [`REUSE.toml`][reuse-toml], [`.semgrep.yml`][semgrep], and
  the four C# test fixtures in `tools/ci/semgrep/testdata/` (`no-assembly-load.cs`,
  `no-datetime-now.cs`, `no-new-httpclient.cs`, `no-process-start.cs`).
- **Full text**: [`LICENSE`][license] and `LICENSES/GPL-3.0-or-later.txt`.

### `EUPL-1.2`

Covers CI, scanner, hook, and governance tooling copied from
[lusoris/SnatchArr][snatcharr] or adopted with the governance harness:

- **Override rule in [`REUSE.toml`][reuse-toml]**: `renovate.json` and
  `release-please-config.json` carry `precedence = "override"` with `EUPL-1.2` because
  JSON files cannot hold comments.
- **Explicit SPDX headers**:
  - `tools/ci/gitleaks_scan.sh`, `tools/ci/secret_scan.py`, `tools/ci/semgrep_scan.py`,
    `tools/ci/semgrep_scan_test.sh`, `tools/ci/status.sh`, `tools/ci/status_test.sh`,
    `tools/ci/tool-versions.env`, `tools/ci/trivy_scan.py`,
    `tools/ci/trivy_scan_test.py`, `tools/ci/workflow-check.sh`,
    `tools/ci/workflow-check_test.sh`, and `tools/ci/zizmor-requirements.txt`.
  - `.config/hooks/commit-msg.sh`, `.config/hooks/commit-msg_test.sh`,
    `.config/agent/hooks/block_evasion.py`, `.config/lefthook/engine.sh`, and
    `.config/reuse/requirements.txt`.
  - `.agents/skills/adhd-format/SKILL.md`, `.agents/skills/caveman/SKILL.md`, and
    `.agents/skills/social-text/SKILL.md` (mirrored under `.claude/skills/`).
- **Site stylesheets**: The `docs/stylesheets/**` override covers `site.css` from
  `vidiko/vmafx` and `material-commands.css` from `plurano/lineamentum`.
  Both use `EUPL-1.2`.
- **Full text**: [`LICENSES/EUPL-1.2.txt`][eupl].

### `OFL-1.1`

Covers the two fonts this site serves itself, Inter and JetBrains Mono, under
`docs/assets/fonts/`. Each folder holds the upstream licence text.

### Upstream MIT notices on adapted skills

Each adapted skill directory under `.agents/skills/` and `.claude/skills/` carries its
upstream MIT `LICENSE` notice alongside the adapted `EUPL-1.2` `SKILL.md` file.

## Credits

- The scanner in `tools/ci/secret_scan.py` comes from `tekmora/discord-bot` at commit `70642249`. Its source header records the earlier Last.fm implementation.

- **[jellyfin/jellyfin-plugin-template][template]** at commit `c93225a0` (`GPL-3.0`, by
  the Jellyfin contributors): source of [`LICENSE`][license] and the template layout
  that the planned C# plugin will follow.
- **[lusoris/SnatchArr][snatcharr]** at commit `86dc3376` (`EUPL-1.2`, same author):
  source of the copied CI, scanner, and commit-message scripts, `renovate.json`, and
  `release-please-config.json`, plus reusable commit-policy workflow in `ci.yml`.
- **[plurano/horistes][horistes]**: upstream source checked by
  `.github/workflows/hooks.yml` so `.config/hooks/` stays aligned with its pinned
  commit.
- **[re-actors/alls-green][alls-green]** (`BSD-3-Clause`): GitHub Action that decides
  the `CI success` aggregate check in [`.github/workflows/ci.yml`][ci].
- **Adapted agent text-register skills**: `caveman` is adapted from
  [JuliusBrussee/caveman][caveman] by Julius Brussee and contributors (MIT), and
  `adhd-format` and `social-text` are adapted from [ayghri/i-have-adhd][adhd] by Ayoub
  Ghriss and contributors (MIT).

[adhd]: https://github.com/ayghri/i-have-adhd
[agents]: https://github.com/jellysin/plugin-snatcharr/blob/main/AGENTS.md
[alls-green]: https://github.com/re-actors/alls-green
[caveman]: https://github.com/JuliusBrussee/caveman
[changelog]: https://github.com/jellysin/plugin-snatcharr/blob/main/CHANGELOG.md
[ci]: https://github.com/jellysin/plugin-snatcharr/blob/main/.github/workflows/ci.yml
[contrib]: https://github.com/jellysin/plugin-snatcharr/blob/main/CONTRIBUTING.md
[eupl]: https://github.com/jellysin/plugin-snatcharr/blob/main/LICENSES/EUPL-1.2.txt
[horistes]: https://github.com/plurano/horistes
[license]: https://github.com/jellysin/plugin-snatcharr/blob/main/LICENSE
[makefile]: https://github.com/jellysin/plugin-snatcharr/blob/main/Makefile
[release-helper]: https://github.com/jellysin/release-helper
[reuse-toml]: https://github.com/jellysin/plugin-snatcharr/blob/main/REUSE.toml
[rw]: https://github.com/jellysin/plugin-snatcharr/blob/main/.github/workflows/reuse.yml
[security]: https://github.com/jellysin/plugin-snatcharr/blob/main/SECURITY.md
[semgrep]: https://github.com/jellysin/plugin-snatcharr/blob/main/.semgrep.yml
[snatcharr]: https://github.com/lusoris/SnatchArr
[standards]: https://github.com/jellysin/plugin-snatcharr/blob/main/.standards.yaml
[template]: https://github.com/jellyfin/jellyfin-plugin-template
