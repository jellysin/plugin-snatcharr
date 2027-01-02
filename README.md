<!--
SPDX-FileCopyrightText: 2026 lusoris <lusoris@pm.me>

SPDX-License-Identifier: GPL-3.0-or-later
-->
<!-- markdownlint-disable MD013 MD023 MD033 MD036 MD041 -->

# JellySin SnatchArr

JellySin SnatchArr will bring scene details and images from [SnatchArr](https://github.com/lusoris/SnatchArr) into [Jellyfin](https://jellyfin.org/).

[![CI](https://img.shields.io/github/actions/workflow/status/jellysin/plugin-snatcharr/ci.yml?branch=main&style=for-the-badge&label=CI&labelColor=111a35)](https://github.com/jellysin/plugin-snatcharr/actions/workflows/ci.yml)
[![License GPL-3.0-or-later](https://img.shields.io/badge/License-GPL--3.0--or--later-8b5cf6?style=for-the-badge&labelColor=111a35)](LICENSE)
[![Documentation](https://img.shields.io/badge/Docs-Project_plan-06b6d4?style=for-the-badge&labelColor=111a35)](https://jellysin.github.io/plugin-snatcharr/)

<div align="center">

<picture>
  <source media="(max-width: 600px)" srcset="docs/assets/readme-phone.png">
  <img src="docs/assets/readme.png" width="100%" alt="plugin-snatcharr — companion for Jellyfin. A rope hoist lifts cargo onto a stone landing.">
</picture>

</div>

**There is nothing to install yet: the plugin code is not written.**

If you run SnatchArr next to Jellyfin, the plugin is meant to bring adult scene
details and image sets into Jellyfin and to pass requests on to SnatchArr. For now this
repository holds the plan, the licence and the checks that the code will have to pass.

To follow the work, read the
[design](https://jellysin.github.io/plugin-snatcharr/design/) or watch this repository
for its first installable build.

**[Documentation](https://jellysin.github.io/plugin-snatcharr/)** ·
[Get started](https://jellysin.github.io/plugin-snatcharr/get-started/) ·
[Reference](https://jellysin.github.io/plugin-snatcharr/reference/) ·
[Status](https://jellysin.github.io/plugin-snatcharr/status/)

## Why plugin-snatcharr

Jellyfin loads server plugins directly into its process and links against its
GPL-licensed assemblies. Keeping the Jellyfin integration in `plugin-snatcharr` gives
it a dedicated `GPL-3.0-or-later` repository and a permanent plugin identity so
Jellyfin can pull adult scene metadata, expose image-set galleries, and route requests
to [SnatchArr](https://github.com/lusoris/SnatchArr) once the plugin code lands.

## Get started

Nothing can be installed into Jellyfin yet because no compiled plugin exists.
To inspect the repository and run its current governance and CI script checks locally:

```bash
git clone https://github.com/jellysin/plugin-snatcharr.git
cd plugin-snatcharr
make verify-all
```

Because the plugin has no C# code yet, `make verify-all` runs the governance audit and
the planted test cases of the CI scripts; the .NET build and test targets will join it
with the plugin code. See [docs/get-started.md](docs/get-started.md) for prerequisites
and details.

## Architecture

```mermaid
%%{init: {'theme':'base','themeVariables':{'primaryColor':'#111a35','primaryTextColor':'#e2e8f0','primaryBorderColor':'#06b6d4','lineColor':'#3b82f6','secondaryColor':'#111a35','tertiaryColor':'#111a35'}}}%%
flowchart LR
  JF["Jellyfin server"] --> PS["plugin-snatcharr (not written yet)"]
  PS --> SA["SnatchArr"]
  PS --- M1["Scene metadata"]
  PS --- M2["Image-set galleries"]
  PS --- M3["Request routing"]

  classDef cyan fill:#111a35,stroke:#06b6d4,stroke-width:2px,color:#e2e8f0
  classDef blue fill:#111a35,stroke:#3b82f6,stroke-width:2px,color:#e2e8f0
  classDef violet fill:#111a35,stroke:#8b5cf6,stroke-width:2px,color:#e2e8f0

  class JF,M1 cyan
  class PS,M2 blue
  class SA,M3 violet
```

The planned plugin runs inside the Jellyfin server process as a library with no
standalone service of its own. Its permanent Jellyfin plugin GUID is
`040a8e66-1be2-4e9b-befb-89a889fdb229`, generated once at repository creation so
Jellyfin can identify the plugin across updates and catalog releases. The design record
is [ADR-0028][adr28] in `lusoris/SnatchArr`; see [docs/design.md](docs/design.md).

## Guides and reference

- [Documentation home](docs/index.md)
- [Get started](docs/get-started.md)
- [Design, plugin identity, and GPL rationale](docs/design.md)
- [Repository layout, file licences, and credits](docs/reference.md)
- [Current status and planned work](docs/status.md)
- [Architectural Decision Records](docs/adr/README.md)
- [Security policy](SECURITY.md)

## Contribute

Contributions follow the High-Integrity Systems Standard (HISS) and modernized NASA JPL
Power-of-10 rules in [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md):
bounded control flow and loops, a 60-line function cap, checked errors, zero warnings,
3D testing (positive, negative, and boundary cases), and Conventional Commits with DCO
sign-off. Run `make verify-all` locally before opening a pull request.

## Support

- **Issues**: [GitHub Issues](https://github.com/jellysin/plugin-snatcharr/issues) for
  bug reports and tracked tasks.
- **Community**: [Discord](https://discord.gg/xrNmh56vb7) for questions and discussion.
- **Security**: report vulnerabilities privately as described in
  [SECURITY.md](SECURITY.md) rather than opening a public issue.

## Roadmap and releases

No installable plugin release exists yet; the releases recorded in
[CHANGELOG.md](CHANGELOG.md) so far cover repository documentation only. Planned
implementation slices are tracked in
[GitHub Milestones](https://github.com/jellysin/plugin-snatcharr/milestones) alongside
[ADR-0028][adr28] and summarized in [docs/status.md](docs/status.md).

## Name

**JellySin** (said "JELLY-sin") joins Jellyfin with sin: a little temptation for your
media server. **SnatchArr** (said "snatch-ar") is the application the plugin talks to.

## Upstream and licence

This repository is licensed under `GPL-3.0-or-later` (see [LICENSE](LICENSE)). That
licence covers the plugin code and everything written for this repository.

- **Why GPL**: the plugin loads into the Jellyfin server and links against its
  GPL-licensed assemblies, so the plugin and Jellyfin form one combined work.
  `GPL-3.0-or-later` is also the licence of [jellyfin/jellyfin-plugin-template][tmpl],
  whose notice this repository carries.
- **Why it differs from SnatchArr**: [SnatchArr](https://github.com/lusoris/SnatchArr)
  itself is `EUPL-1.2`. The plugin's licence was chosen once, on 2026-10-24, because of
  the Jellyfin linkage; it is a permanent choice, not a temporary exception.
- **Credits and copied tooling**: the `LICENSE` text comes from
  [jellyfin/jellyfin-plugin-template][tmpl] at commit `c93225a0` (`GPL-3.0`, by the
  Jellyfin contributors), and the plugin code will follow that template's layout. The
  CI, scanner, and commit-message tooling is copied from
  [lusoris/SnatchArr](https://github.com/lusoris/SnatchArr) at commit `86dc3376` and
  keeps its `EUPL-1.2` licence (same author; see [REUSE.toml](REUSE.toml) and per-file
  headers, verified by `reuse lint` on every pull request). `LICENSES/` holds the GPL, EUPL and OFL
  licence texts; see [docs/reference.md](docs/reference.md) for the per-file mapping
  and skill credits.

[adr28]: https://github.com/lusoris/SnatchArr/blob/main/docs/adr/0028-jellyfin-plugin.md
[tmpl]: https://github.com/jellyfin/jellyfin-plugin-template

<!-- praetor:readme-governance:start -->
[![HISS Adopted][praetor-hiss-badge]][praetor-hiss-agents]

Praetor manages this repository's declared governance policy. This managed
block records adoption state; it is not a verification certificate.

**Verification**: `make verify-all` runs the repository's configured
verification cascade.

**HISS Audit**: `praetorctl audit` enforces policy, generated-surface
integrity, and the debt ratchet.

**Context Sync**: `praetorctl compile-context --verify` verifies every
generated agent context against `AGENTS.md`.

**Debt Baseline**: `.standards-baseline.json` anchors the debt ratchet at
3 recorded infractions; audit forbids growth.

[praetor-hiss-badge]: https://img.shields.io/badge/Standards-HISS%20Adopted%20(3%20baselined)-yellow
[praetor-hiss-agents]: https://github.com/jellysin/plugin-snatcharr/blob/HEAD/AGENTS.md
<!-- praetor:readme-governance:end -->
