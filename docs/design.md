<!--
SPDX-FileCopyrightText: 2026 lusoris <lusoris@pm.me>

SPDX-License-Identifier: GPL-3.0-or-later
-->

# Design

!!! note "Planned plugin: no plugin code exists yet"

    `plugin-snatcharr` is a planned Jellyfin server plugin. No C# plugin code exists
    yet. This page records its intended role, design record, permanent GUID, and
    `GPL-3.0-or-later` licence decision.

## What the plugin is meant to do

`plugin-snatcharr` is a companion plugin that loads into a Jellyfin media server and
connects Jellyfin to [SnatchArr][snatcharr]. As noted in [`.standards.yaml`][standards],
it is a server plugin library loaded by Jellyfin rather than a standalone service.

Its planned scope covers three integration points between Jellyfin and SnatchArr:

- **Adult scene metadata**: supply scene metadata from SnatchArr to Jellyfin.
- **Image-set galleries**: expose SnatchArr image-set galleries in Jellyfin.
- **Request routing**: route requests from Jellyfin to SnatchArr.

When the C# code is written, it will follow the project layout of
[jellyfin/jellyfin-plugin-template][template], the High-Integrity Systems Standard
(HISS) rules in [`CONTRIBUTING.md`][contrib], and the C# Semgrep rules already enforced
in [`.semgrep.yml`][semgrep]:

- Inject `IHttpClientFactory` or an injected `HttpClient` rather than calling
  `new HttpClient(...)`, keeping timeouts and socket reuse under Jellyfin's client
  management (HISS-02).
- Inject `TimeProvider` rather than reading `DateTime.Now`, `DateTime.UtcNow`,
  `DateTimeOffset.Now`, or `DateTimeOffset.UtcNow` directly, so tests stay
  deterministic (HISS-02).
- Never spawn external processes with `Process.Start(...)` or
  `new ProcessStartInfo(...)` inside the media server process (HISS-08).
- Never load assemblies dynamically with `Assembly.Load*(...)` or instantiate types by
  string name with `Activator.CreateInstance(...)` (HISS-08).

## Design record

The architectural design record for this plugin is [ADR-0028][adr28] in the
`lusoris/SnatchArr` repository.

Repository-local architectural decision records for `plugin-snatcharr` live under
`docs/adr/`. Under HISS-14, accepted records in `docs/adr/` are append-only: changing a
decision adds a new record that supersedes the earlier one rather than editing it in
place. No local decision is recorded there yet.

## Plugin identity

The permanent Jellyfin plugin GUID is:

```text
040a8e66-1be2-4e9b-befb-89a889fdb229
```

This GUID was generated once when the repository was created and never changes. Jellyfin
uses a plugin's GUID to tell installed plugins apart and to match updates from a plugin
catalog.

## Why GPL

This repository is licensed under `GPL-3.0-or-later` (see [`LICENSE`][license]). That
licence covers the planned plugin code and everything written for this repository.

- **Linkage with Jellyfin**: the plugin loads directly into the Jellyfin server process
  and links against Jellyfin's GPL-licensed assemblies, so the plugin and Jellyfin form
  one combined work under copyright law. `GPL-3.0-or-later` is also the licence of
  [jellyfin/jellyfin-plugin-template][template], whose licence notice this repository
  carries.
- **Why it differs from SnatchArr**: [SnatchArr][snatcharr] itself is licensed under
  `EUPL-1.2`. Choosing `GPL-3.0-or-later` for `plugin-snatcharr` was a one-time,
  permanent choice made on 2026-10-24 because of the Jellyfin linkage, not a temporary
  exception.
- **Copied tooling**: CI, scanner, and commit-message files copied from SnatchArr keep
  their `EUPL-1.2` licence. [`REUSE.toml`][reuse-toml] and per-file SPDX headers record
  which licence applies to every file, and `reuse lint` verifies that mapping on every
  pull request.

See [Reference](reference.md) for the per-file licence table and upstream credits, and
[Status](status.md) for current implementation progress.

[adr28]: https://github.com/lusoris/SnatchArr/blob/main/docs/adr/0028-jellyfin-plugin.md
[contrib]: https://github.com/jellysin/plugin-snatcharr/blob/main/CONTRIBUTING.md
[license]: https://github.com/jellysin/plugin-snatcharr/blob/main/LICENSE
[reuse-toml]: https://github.com/jellysin/plugin-snatcharr/blob/main/REUSE.toml
[semgrep]: https://github.com/jellysin/plugin-snatcharr/blob/main/.semgrep.yml
[snatcharr]: https://github.com/lusoris/SnatchArr
[standards]: https://github.com/jellysin/plugin-snatcharr/blob/main/.standards.yaml
[template]: https://github.com/jellyfin/jellyfin-plugin-template
