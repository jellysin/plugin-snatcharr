---
hide: [navigation, toc]
---
<!--
SPDX-FileCopyrightText: 2026 lusoris <lusoris@pm.me>

SPDX-License-Identifier: GPL-3.0-or-later
-->

<div class="vx-hero" markdown>

<div class="vx-hero__intro" markdown>

# JellySin SnatchArr

JellySin SnatchArr is a planned Jellyfin plugin that will connect your Jellyfin
server to [SnatchArr](https://github.com/lusoris/SnatchArr).

There is nothing to install yet: the plugin code is not written.

[Get started](get-started.md){ .md-button .md-button--primary }
[Design](design.md){ .md-button }

</div>

<div class="vx-hero__command" markdown>

Clone the repository (governance and CI checks only; no plugin code yet):

```text
git clone https://github.com/jellysin/plugin-snatcharr.git
```

</div>

</div>

## Start here

<div class="vx-steps" markdown>

1. **Check the status.** See [Status](status.md) for what exists today and what waits.

1. **Read the design.** See [Design](design.md) for the scope, GUID, and GPL licence.

1. **Clone and verify.** Follow [Get started](get-started.md) to run the local checks.

1. **Inspect the tree.** See [Reference](reference.md) for file layout and credits.

</div>

## What it is planned to do

- Load into a Jellyfin media server as an in-process server plugin connected to
  [SnatchArr](https://github.com/lusoris/SnatchArr).
- Supply adult scene metadata from SnatchArr to Jellyfin.
- Expose image-set galleries in Jellyfin.
- Handle request routing between Jellyfin and SnatchArr.

## How it is planned to fit

The planned plugin loads into the Jellyfin server and talks to SnatchArr for scene
metadata, image-set galleries, and request routing.

<div class="vx-figure" markdown>

![Jellyfin to plugin-snatcharr to SnatchArr](assets/how-it-works.light.svg#only-light)
![Jellyfin to plugin-snatcharr to SnatchArr](assets/how-it-works.dark.svg#only-dark)

</div>

## The name

**JellySin** (said "JELLY-sin") joins Jellyfin with sin: a little temptation for your
media server.

**plugin-snatcharr** joins "Jellyfin plugin" with "SnatchArr" (said "snatch-ar"), the
application the plugin talks to.

The v0.1.0 release contains documentation only. See [Status](status.md) for current progress.
