<!--
SPDX-FileCopyrightText: 2026 lusoris <lusoris@pm.me>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Status

!!! note "Planned plugin: no plugin code exists yet"

    `plugin-snatcharr` is in its pre-code setup stage. No C# plugin code, compiled
    binary, or Jellyfin plugin catalog manifest exists yet.

## What exists today

- **Plugin identity and licensing**: the permanent plugin GUID
  (`040a8e66-1be2-4e9b-befb-89a889fdb229`), [`LICENSE`][license] (`GPL-3.0-or-later`),
  `LICENSES/`, and [`REUSE.toml`][reuse-toml] are in place and verified by `reuse lint`
  on every pull request (see [Design](design.md) and [Reference](reference.md)).
- **CI and security gates**: [`.github/workflows/ci.yml`][ci] and sibling workflows
  run Conventional Commits and DCO checks, GitHub Actions workflow and digest-pin
  checks (`actionlint` and `zizmor`), full-history secret scanning (`gitleaks`), custom
  C# Semgrep rules ([`.semgrep.yml`][semgrep]) verified against planted test fixtures,
  and Trivy file and lockfile scanning with GitHub code-scanning SARIF upload
  ([`SECURITY.md`][security]).
- **Governance and agent harness**: HISS policy, [`AGENTS.md`][agents], `lefthook.yml`,
  and [`Makefile`][makefile] (`make verify-all`) enforce context compilation, caveman
  register checks, debt-ratchet auditing, and CI script self-tests.

## What does not exist yet

- **C# plugin implementation**: there are no `.csproj` or `.sln` files, no Jellyfin
  plugin entrypoint class, and no `.NET` build or test targets in
  [`Makefile`][makefile]. (The four `.cs` files in `tools/ci/semgrep/testdata/` are
  Semgrep rule fixtures, not plugin code.)
- **SnatchArr integration features**: adult scene metadata fetching, image-set
  galleries, request routing, and Jellyfin plugin settings screens are not written yet.
- **Installable releases**: no compiled plugin package or Jellyfin repository manifest
  has been released. [`CHANGELOG.md`][changelog] records `0.1.0` (2026-10-27) for
  initial repository licence documentation only, not an installable Jellyfin plugin.

## Where planned work lives

- **Design record**: [ADR-0028][adr28] in `lusoris/SnatchArr` defines the plugin's
  intended role alongside SnatchArr.
- **Milestones**: [jellysin/plugin-snatcharr milestones][milestones] group planned
  delivery slices.
- **Issues**: [jellysin/plugin-snatcharr issues][issues] track individual work items.
- **Community**: [Discord][discord] hosts project discussion.

See [Get started](get-started.md) to clone the repository and run the checks that exist
today.

[adr28]: https://github.com/lusoris/SnatchArr/blob/main/docs/adr/0028-jellyfin-plugin.md
[agents]: https://github.com/jellysin/plugin-snatcharr/blob/main/AGENTS.md
[changelog]: https://github.com/jellysin/plugin-snatcharr/blob/main/CHANGELOG.md
[ci]: https://github.com/jellysin/plugin-snatcharr/blob/main/.github/workflows/ci.yml
[discord]: https://discord.gg/xrNmh56vb7
[issues]: https://github.com/jellysin/plugin-snatcharr/issues
[license]: https://github.com/jellysin/plugin-snatcharr/blob/main/LICENSE
[makefile]: https://github.com/jellysin/plugin-snatcharr/blob/main/Makefile
[milestones]: https://github.com/jellysin/plugin-snatcharr/milestones
[reuse-toml]: https://github.com/jellysin/plugin-snatcharr/blob/main/REUSE.toml
[security]: https://github.com/jellysin/plugin-snatcharr/blob/main/SECURITY.md
[semgrep]: https://github.com/jellysin/plugin-snatcharr/blob/main/.semgrep.yml
