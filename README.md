# AdiBags Forever

**Unofficial port of [AdiBags](https://github.com/AdiAddons/AdiBags) for World of Warcraft: Forever.**

AdiBags Forever shows the contents of your bags in a single window and sorts the items into sections with smart filters. It is the original AdiBags by Adirelle and its contributors, adapted to the WoW: Forever client (patch 1.60.x, `## Interface: 16001`).

> This is not an official AdiBags release. Please do not report problems with this port to the original AdiBags project.

## Credits

- **AdiBags** was created by **Adirelle** (Copyright 2010-2021) and later maintained by the AdiBags contributors, who are listed in the commit history.
  Original repository: <https://github.com/AdiAddons/AdiBags>
- The port to WoW: Forever was made by **DocCr0c**: <https://github.com/DocCr0c/AdiBags-Forever>. That repository is no longer maintained; this one, maintained by **Vichaoss**, continues from its last commit (`8fe120d`).
- AdiBags Forever is based on upstream commit `10808e8` (version 1.10.29, 2024-09-07). The full upstream history is kept in this repository.
- All credit for the addon itself goes to the original authors. The port only adds the changes needed for WoW: Forever, listed in [CHANGELOG.md](CHANGELOG.md).

## What is different from AdiBags

- Loads on WoW: Forever only (`AdiBags_Camelot.toc`; `Camelot` is the internal game type name of Forever). The TOC files for Retail and the Classic flavours are removed.
- Detects the Forever client (`WOW_PROJECT_CAMELOT`) and uses the retail code paths.
- Supports the Forever bag layout: backpack, four bags and the reagent bag. Code for the reagent bank and the Warband bank, which Forever does not have, is switched off.
- Supports the Forever bank: the character bank tabs are shown in the AdiBags bank window. The bag panel of the bank shows the tab sockets (put a bag in or take it out) and a button that purchases the next tab.
- The upstream "this addon is deprecated" popup is removed.
- Fixes for known upstream issues (2026-12-02): item links with the new quality color prefix (#1024), caged battle pets (#1025, #1026), Masque skin changes (#1029) and trade goods from expansions missing from the expansion list.

Changes are dated in [CHANGELOG.md](CHANGELOG.md). Modification notice: this repository contains modified versions of the AdiBags source files, changed by DocCr0c from 2026-12-02 on and by Vichaoss from 2026-12-26 on. The bag highlight and two theme fixes are based on another GPL-3 port, "AdiBags Forever" (v1.10.29-forever.1) on CurseForge. The commit history shows every change with its author and date.

## Installation

1. Download the latest `AdiBags` zip file.
2. Close WoW: Forever.
3. Extract the zip into the Forever AddOns folder, so that you get `..._forever_/Interface/AddOns/AdiBags/` and `..._forever_/Interface/AddOns/AdiBags_Config/`.
4. Remove any other copy of AdiBags from that folder first.
5. Start the game and enable "AdiBags Forever" in the addon list.

The folder is named `AdiBags` on purpose: existing AdiBags plugins that declare `## Dependencies: AdiBags` keep working.

Configuration: `/adibags` or `/adb`, the Blizzard options panel, or right-click on an empty spot in the bag window (if enabled).

## Known limitations

- **Bank:** the bank window is tested outside the game, on Blizzard's own bank code, but not in the game yet. Tab names, tab icons and the per-tab deposit settings of Blizzard's bank window are not shown.
- **Keyring:** the keyring button opens Blizzard's own keyring window; keys are not shown in the AdiBags window yet.
- **Settings:** during the Forever beta the client did not load saved addon settings after a restart. If your AdiBags settings reset on every login, that is a client issue, not an AdiBags one.
- The port has only been tested on WoW: Forever. Plugins written for AdiBags may need their own updates.

## Reporting bugs

Open an issue in this repository and paste the full error text. To see it, install [BugGrabber](https://www.curseforge.com/wow/addons/bug-grabber) and [BugSack](https://www.curseforge.com/wow/addons/bugsack).

## Development

`npm test` (Node 20 or later) runs the addon outside the game, on Blizzard's own bag and bank code and on [Elune](https://github.com/meorawr/elune), a Lua 5.1 with WoW's taint rules. The first run downloads Elune, Blizzard's interface files and the Ace3 libraries into `tests/vendor`, which is never committed or packaged.

A tag `vX.Y` (or `vX.Y-betaN`) runs the tests, packages the addon and publishes it.

## License

AdiBags Forever is free software under the **GNU General Public License v3** (or later), like the original AdiBags. See [LICENSE](LICENSE). All original copyright notices are kept. It comes without any warranty. If you share a modified version, it has to stay under the same license, with its source code and these notices.
