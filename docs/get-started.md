<!--
SPDX-FileCopyrightText: 2026 lusoris <lusoris@pm.me>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Get started

!!! note "Planned plugin: no plugin code exists yet"

    The [releases published so far](https://github.com/jellysin/plugin-snatcharr/releases)
    cover repository documentation only and contain no plugin ZIP to install on a
    Jellyfin server.

## Nothing to install yet

This repository currently holds the permanent plugin GUID, the `GPL-3.0-or-later`
licence configuration, and the CI, security, and governance checks. No compiled `.dll`,
release `.zip`, or Jellyfin plugin repository manifest has been published.

## What will be needed

Only the high-level components stated in the repository sources are known today:

- **Jellyfin server**: the plugin is designed as a server plugin that loads into the
  Jellyfin process and links against its GPL-licensed assemblies.
- **[SnatchArr][snatcharr]**: the application the plugin connects Jellyfin to for adult
  scene metadata, image-set galleries, and request routing.
- **.NET SDK (for contributors)**: the planned plugin is a C# and .NET library following
  the layout of [jellyfin/jellyfin-plugin-template][template], as declared in
  [`.standards.yaml`][standards] and [`Makefile`][makefile].

Specific Jellyfin server versions, SnatchArr versions, and .NET SDK versions are not
declared in this repository yet.

## Follow progress

- **Design record**: [ADR-0028][adr28] in the `lusoris/SnatchArr` repository.
- **Milestones**: [GitHub milestones][milestones] track planned implementation work.
- **Issues**: [GitHub issues][issues] track open tasks and defects.
- **Repository state**: [Status](status.md) lists what exists today and what remains.
- **Community**: [Discord][discord] for questions and project updates.

## Get the source and run the checks

Contributors who want to inspect the repository or work on governance, documentation,
or CI tooling can clone the repository and run its verification targets.

```bash
git clone https://github.com/jellysin/plugin-snatcharr.git
cd plugin-snatcharr
```

### Local verification gate

[`Makefile`][makefile] defines `make verify-all` as the repository verification gate.
Because no C# plugin code exists yet, `make verify-all` runs two targets today and will
add the .NET build and test targets when the plugin code lands:

```bash
make verify-all
```

1. **`make governance-verify`**: runs `praetorctl compile-context --verify`,
   `praetorctl caveman check --configured-sources`, and `praetorctl audit` (requires
   `praetorctl`, resolved through `.config/praetor/engine.mk`).
2. **`make ci-scripts-verify`**: runs the planted test cases of the commit-message hook
   (`.config/hooks/commit-msg_test.sh`), the CI status rule-table check
   (`tools/ci/status_test.sh` and `tools/ci/status.sh .github/workflows/ci.yml`),
   the Semgrep wrapper (`tools/ci/semgrep_scan_test.sh`), and the Trivy wrapper
   (`tools/ci/trivy_scan_test.py` and `python3 -I -m py_compile` on the Python scan
   scripts). Requires POSIX `sh`, `python3`, `jq`, `awk` and Git. No container image is needed.

### Additional checks

- **Workflow linting (`make workflows-lint`)**: runs `tools/ci/workflow-check_test.sh`
  and `tools/ci/workflow-check.sh` (`actionlint` and `zizmor` action-pin checks). This
  target is separate from `make verify-all` because it needs `bash`, `jq`, Python 3 with `venv`, Docker, network
  access, and a read-only `GH_TOKEN`; the `workflows` job in
  [`.github/workflows/ci.yml`][ci] runs it on pull requests.
- **Licence checks (`reuse lint`)**: [`REUSE.toml`][reuse-toml] and per-file SPDX
  headers declare every file's licence. The `reuse` job in
  [`.github/workflows/reuse.yml`][rw] runs `reuse lint` (`reuse` 6.x) on pull requests,
  and `lefthook.yml` runs it locally when `reuse` 6.x is installed.

Before submitting changes, review [`CONTRIBUTING.md`][contrib] for the High-Integrity
Systems Standard (HISS) rules, 3D testing requirements, and Conventional Commits format.
See [Design](design.md) for the plugin identity and licence rationale, and
[Reference](reference.md) for the full repository layout.

[adr28]: https://github.com/lusoris/SnatchArr/blob/main/docs/adr/0028-jellyfin-plugin.md
[ci]: https://github.com/jellysin/plugin-snatcharr/blob/main/.github/workflows/ci.yml
[contrib]: https://github.com/jellysin/plugin-snatcharr/blob/main/CONTRIBUTING.md
[discord]: https://discord.gg/xrNmh56vb7
[issues]: https://github.com/jellysin/plugin-snatcharr/issues
[makefile]: https://github.com/jellysin/plugin-snatcharr/blob/main/Makefile
[milestones]: https://github.com/jellysin/plugin-snatcharr/milestones
[reuse-toml]: https://github.com/jellysin/plugin-snatcharr/blob/main/REUSE.toml
[rw]: https://github.com/jellysin/plugin-snatcharr/blob/main/.github/workflows/reuse.yml
[snatcharr]: https://github.com/lusoris/SnatchArr
[standards]: https://github.com/jellysin/plugin-snatcharr/blob/main/.standards.yaml
[template]: https://github.com/jellyfin/jellyfin-plugin-template
