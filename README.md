# ApakUI

A lightweight UI addon suite for **World of Warcraft: Legion 7.3.5** (WoW Legion, Interface 70300): unit frames, party, raid and boss frames, action bars, minimap, bags and progress bars.

## Install
1. Close the game.
2. Download the `ApakUI-<version>.zip` of the latest release (**Releases**, on the right of this page) and unzip it.
3. Copy the `ApakUI_*` folders into `<World of Warcraft>\Interface\AddOns\`, so that for example
   `<World of Warcraft>\Interface\AddOns\ApakUI_Core\ApakUI_Core.toc` exists.
4. Start the game and make sure the ApakUI entries are ticked in the AddOns list at the character screen.

## First steps
- `/apaui` opens the settings. Frames can be moved with **General > Unlock frames** (drag them, then lock).
- Every part can be switched off in General (Unit Frames, Action Bars, Minimap, Progress Bars, Loot Frames, Bags). A part that is off costs nothing.
- Profiles (copy, reset, share between characters): `/apaui` > Profiles.

## The parts
| Folder | What it is |
|---|---|
| `ApakUI_Core` | Settings, profiles, loads the other parts on demand (`/apaui`) |
| `ApakUI_oUF` | A copy of the oUF library used by the unit frames (MIT licence) |
| `ApakUI_UnitFrames` | Player, target, focus, pet, boss, party and raid frames |
| `ApakUI_Options` | The settings window (only loads when you open it) |
| `ApakUI_Actionbars` | Skin for the game's own action buttons, bars, bags and micro menu |
| `ApakUI_Minimap` | Minimap shape, header, buttons, icon grabber, world map extras |
| `ApakUI_Progress` | Experience, reputation, honor and artifact power bars |
| `ApakUI_Loot` | Position and size of the loot roll windows and alerts |
| `ApakUI_Bags` | Bags, bank and reagent bank in one window |
| `ApakUI_OneBag` | The light alternative to `ApakUI_Bags`: every bag in one plain window |
| `ApakUI_Details` | A skin for the Details! damage meter (does nothing without Details!) |
| `ApakUI_Portraits` | Optional: class and spec icon art for the portraits (about 19 MB) |

## Important
- ApakUI replaces the game's own unit frames, action bar look, minimap, bags, loot roll windows and experience bars.
  Switch off other addons that do the same (ShadowedUnitFrames, other oUF layouts, Bartender, Dominos, Backpack, ElvUI)
  or they will fight over the same frames.
- `ApakUI_Portraits` is optional. Without it the frames show the game's own class icons, or a 2D picture / 3D model
  (`/apaui` > a frame > General > Portrait Image).

## More fonts and bar textures (optional)
The unit frames and the progress bars start with the game's own fonts and bar textures. For more choices, install any
addon that provides **LibSharedMedia-3.0** fonts or bar textures: ApakUI finds them by itself and adds them to its
lists in `/apaui`. ApakUI does not include the library. One such addon is SharedMedia:
<https://www.curseforge.com/wow/addons/sharedmedia/files/all?page=1&pageSize=20&version=7.0.3&showAlphaFiles=hide>

## Support
ApakUI is free. If you enjoy it and would like to leave a tip, you can do so on Ko-fi:
<https://ko-fi.com/apaki>

## Art credits
The portrait icons in `ApakUI_Portraits` come in three styles: the class icons, *Flat Style* (class) and
*Flat Cartoonish* (class and spec).

## Licence
ApakUI is released under the GNU General Public License, version 3 (see `LICENSE`).

`ApakUI_oUF` is a copy of the oUF library, version 7.0.16, by Trond A Ekseth, Val Voronov, Adrian L Lange,
Rainrider and contributors. It keeps its own MIT licence (`ApakUI_oUF/LICENSE`); what was changed is listed in
`ApakUI_oUF/README_APAKUI.md`. The original oUF can be downloaded here:
<https://www.curseforge.com/wow/addons/ouf/files/all?page=1&pageSize=20&version=7.3.5&showAlphaFiles=hide>
