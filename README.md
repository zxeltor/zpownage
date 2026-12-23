# ZPownage [![GitHub release (latest by date)](https://img.shields.io/github/v/release/zxeltor/zpownage)](https://github.com/zxeltor/zpownage/releases/latest)
A World of Warcraft (Retail & Forever) addon which tracks party kills and awards the player with Unreal Tournament style achievements.

![ZPownageLogo](/Screenshots/BoomkinDance_400x400.png?v17-10-2021)

## Overview
This addon tracks party kills and awards the player with Unreal Tournament style achievements. Multi-kills, killing sprees, and special combat events are displayed as animated, tier-colored banners on screen, accompanied by audio playback from the Unreal Tournament Announcer or Duke Nukem one-liners. It also includes an optional Mini Streak HUD, personal records & session stats tracking, granular content/event filters, and a standalone tabbed Settings window.

__Note:__ This addon is for fun only. This has no effect on your official in-game statistics tracked by Blizzard.

## Versions
- __v3.1.0:__ Added separate **Player (PvP)** and **Non-Player (PvE)** kill type filters, independent PvP/PvE streaks and stats (with Stats tab category toggles and `/zp stats [pvp|pve]`), **Boss Kill** (`BOSS SLAIN!`) encounter victory announcements, optional **pet killing blow** fallback tracking, and `PvP`/`PvE` prefixes plus right-click-to-open-settings on the Mini Streak HUD.
- __v3.0.0:__ Major overhaul! Added a standalone movable, tabbed Settings window (`/zp`) with a live sound and banner previewer, account-wide settings with optional per-character overrides, animated & draggable tier-colored banners, an audio output channel selector (`Master`, `SFX`, `Dialog`, `Ambience`), an optional Mini Streak HUD (`/zp hud`), personal records & session stats (`/zp stats`) with "NEW PERSONAL BEST!" banners, granular content & event filters, configurable multi-kill window (2s–8s), optional zone-change streak persistence, a "What's New" update popup for returning users, and several bug fixes.
- __v2.0.0:__ Initial commit for WoW Midnight (`12.x`). Due to new API combat restrictions, this addon can no longer track kills by individual player or send messages in chat channels during combat. For the time being, bragging is limited to emotes, and kills are tracked at the party level.

See [CHANGELOG.md](CHANGELOG.md) for the full version history.

## Details
The addon tracks the number of units killed by the player's party. When consecutive kill achievements are reached, an animated tier-colored banner is displayed on screen along with audio playback from your chosen announcer voice pack.

By default, the consecutive kill count resets when you enter a new zone or when your character dies. You can optionally disable zone-change resets in Settings to preserve your streak across zone changes and `/reload`.

__Note(s):__
* If you attack a unit and leave combat before it dies, you won't get credit for the kill.
* By default, tracking is enabled for Battlegrounds and Arenas; Dungeons/Delves, Raids, and Open World can be enabled individually in Settings (or toggled with `/zp pvp`).

## Kill Scoring

### Killing Sprees
Awarded for every 5th kill without dying (tracked separately for PvP and PvE). Breaking your all-time record also displays a __NEW PVP BEST!__ or __NEW PVE BEST!__ banner subtext.

* Killing Spree - 5 kills
* Rampage - 10 kills
* Dominating - 15 kills
* Unstoppable - 20 kills
* Godlike - 25 kills
* Wicked Sick - 30+ kills

### Multiple Kills
Awarded for chaining kills in quick succession (4 seconds apart by default; configurable from 2s to 8s in Settings).

* Double Kill - 2 kills
* Multi Kill - 3 kills
* Mega Kill - 4 kills
* Ultra Kill - 5 kills
* Monster Kill - 6 kills
* Ludicrous Kill - 7 kills
* HOLY S**T - 8+ kills

### Special Events
* First Blood - First kill of a life/streak
* Prepare for Battle - Entering a Battleground
* Boss Kill (BOSS SLAIN!) - Defeating a dungeon or raid boss encounter (displays the boss name as subtext)
* Player Death (POWNED!) - When your character dies

## Settings
Type `/zp` (or `/zpownage`) anytime to open the standalone, movable, tabbed Settings window. You can also launch it from the WoW Options -> AddOns -> ZPownage panel.

* __General__
  * __Content Filters__ - Independently enable or disable tracking in Battlegrounds, Arenas, Dungeons / Delves, Raids, and Open World.
  * __Kill Type Filters__ - Independently enable or disable tracking for __Player Kills (PvP)__ and __Non-Player Kills (PvE)__ (tracked with separate streaks and stats).
  * __Event Announcements__ - Individually toggle First Blood, Multi-Kills, Killing Sprees, Player Death (POWNED!), Prepare for Battle (BG), and Boss Kills.
  * __Kill & Streak Tracking__ - Configure the multi-kill window (2s–8s), choose whether streaks reset on zone changes or persist across zone changes and `/reload`, and toggle pet killing blow credit (Hunter, Warlock, etc.).
  * __Quick Actions__ - Reset current kill count or run a quick test announcement.
  * __Auto-Brag (Multi-Kills Only)__ - Optionally announce multi-kills using emotes.
  * __Settings Profile__ - Preferences are shared account-wide by default, with an optional per-character override toggle.
  * __What's New & Updates__ - Re-open the "What's New" highlights dialog or opt out of future update popups.
* __Audio__
  * __Announcer Voice Pack__ - Switch between the Unreal Tournament Announcer and Duke Nukem one-liners.
  * __Sound Output Channel__ - Choose which WoW audio channel plays announcements (`Master`, `SFX`, `Dialog`, or `Ambience`).
* __Display__
  * __Achievement Banner__ - Customize banner font size and display duration, unlock/drag the banner to any screen position (`/zp move`), or reset it to default.
  * __Mini Streak HUD__ - Enable a compact, movable HUD (`/zp hud`) showing your current `PvP` or `PvE` streak, personal best, and a live multi-kill countdown bar. Right-click (when unlocked) to open Settings, or lock it to make it click-through.
  * __Preview Achievement__ - Test any specific achievement's banner animation and sound pack audio live.
* __Stats__
  * Switch between __Player (PvP)__ and __Non-Player (PvE)__ stats to view your current life streak alongside Session and All-Time personal records (Highest Killing Spree, Highest Multi-Kill, Total Kills, First Bloods, Godlikes, and Deaths), print stats to chat, or reset session / all-time stats per category.
* __Info__
  * In-game slash command reference and WoW Midnight API compatibility notes.

## Mini Streak HUD Behavior
PvP and PvE streaks are tracked independently in the background, while the Mini Streak HUD displays one category at a time (`PvP` in blue or `PvE` in green) along with that category's all-time personal best and live multi-kill countdown bar.

| Scenario | Kill Type Filters | HUD Display Reaction | Background Tracker State |
| :--- | :--- | :--- | :--- |
| **Open World:** On a PvE streak (e.g. `7`), kill an enemy player (solo / readable target) | PvE: ON, PvP: ON | Switches from `PvE Streak: 7 \| Best: <PvE>` to `PvP Streak: 1 \| Best: <PvP>`. Multi-kill bar restarts for PvP. | PvE streak stays preserved at `7`; PvP increments to `1`. |
| **Open World:** Kill another NPC/mob after the player kill above | PvE: ON, PvP: ON | Switches back to `PvE Streak: 8 \| Best: <PvE>`. Multi-kill bar restarts for PvE. | PvE resumes (`7 → 8`); PvP stays preserved at `1`. |
| **Open World:** On a PvE streak (`7`), kill an enemy player | PvE: ON, PvP: OFF | **No change.** Stays on `PvE Streak: 7 \| Best: <PvE>`. | Player kill is ignored. |
| **Open World (grouped & in combat):** Kill an enemy player when combat log target data is restricted (secret GUID) | PvE: ON, PvP: ON/OFF | Stays on `PvE Streak` and increments it (`7 → 8`). | When the target GUID is restricted, Open World kills fall back to the default Open World category (`PvE`). |
| **Open World:** HUD is showing `PvP Streak`, then you disable **Player Kills (PvP)** in Settings | PvE: ON, PvP: ON → OFF | Immediately switches back to `PvE Streak` with your preserved PvE count and best. | Falls back to the enabled `PvE` category. |
| **Open World:** Fresh login, `/zp reset`, or after death (no kills yet) | PvE: ON, PvP: ON | Shows `PvE Streak: 0 \| Best: <PvE>` (defaults to PvE until a PvP kill occurs). | Both streaks are `0`. |
| **Open World:** Fresh login / reset (no kills yet) | PvE: OFF, PvP: ON | Shows `PvP Streak: 0 \| Best: <PvP>`. | Both streaks are `0`. |
| **Battlegrounds / Arenas:** Kill a PvE mob/NPC/pet inside a BG | PvE: ON, PvP: ON | **Stays locked on `PvP Streak`.** Does not switch to PvE or restart the HUD countdown bar for the PvE kill. | PvE streak still increments in the background, but the HUD is always locked to `PvP` in BGs and Arenas. |
| **Dungeons / Raids:** Any kill | PvE: ON, PvP: ON | **Stays locked on `PvE Streak`.** | The HUD is always locked to `PvE` in Dungeons and Raids. |
| **Player dies** in Open World | Any | Clears multi-kill bar; resets to `0` and reverts to the default category (`PvE` if enabled, otherwise `PvP`). | Both PvP and PvE streaks reset to `0`. |
| **Zone change / `/reload`** with *Reset Streak on Zone Change* **OFF** | PvE: ON, PvP: ON | Updates to the new zone's category (BG/Arena → `PvP`, Dungeon/Raid → `PvE`, Open World → last active category, or `PvE` after `/reload`). | Both PvP and PvE streaks are preserved. |

## Audio Playback
Audio playback occurs with each enabled achievement notification. By default, announcements play through the __SFX__ (Sound Effects) channel, which requires Sound Effects to be enabled in WoW Sound settings. You can change the output channel (`Master`, `SFX`, `Dialog`, or `Ambience`) in the __Audio__ tab of `/zp`.

![WowAudioSettings](Screenshots/AudioSettings.jpg?v17-10-2021)

You can test audio playback from the __Display__ tab's Preview Achievement section, the __General__ tab's Test button, or by running `/zp test`.

## Slash Commands
Both `/zp` and `/zpownage` are supported:

* `/zp` - Open or close the ZPownage Settings window.
* `/zp reset` - Reset your current kill streak counter.
* `/zp pvp` - Toggle between PvP Only (Battlegrounds/Arenas) and All Content filters.
* `/zp test` - Test achievement banner display and audio playback.
* `/zp move` - Unlock or lock the achievement banner for dragging.
* `/zp hud` - Toggle the compact Mini Streak HUD on or off.
* `/zp hud lock` - Lock or unlock the Mini Streak HUD position (click-through when locked).
* `/zp hud reset` - Reset the Mini Streak HUD back to its default position.
* `/zp stats [pvp|pve]` - Print PvP and/or PvE session stats and all-time personal records to chat.
* `/zp stats reset [pvp|pve]` - Clear all-time personal records (both categories if omitted).
* `/zp stats reset session [pvp|pve]` - Clear stats and current streak for the current session (both categories if omitted).
* `/zp whatsnew` - Show the "What's New" feature release popup.
* `/zp debug` - Toggle debug logging in chat.

## Download and Installation
### Repositories
ZPownage is automatically published to the following repositories:
* **CurseForge:** https://www.curseforge.com/wow/addons/zpownage
* **Wago Addons:** https://addons.wago.io/addons/zpownage
* **WoWInterface:** https://www.wowinterface.com/downloads/info26297-ZPownage.html
* **GitHub Releases:** https://github.com/zxeltor/zpownage/releases/latest

### AddOn Managers
Any AddOn manager that supports CurseForge, Wago Addons, WoWInterface, or GitHub Releases (`release.json`) can install and update ZPownage automatically:
* **CurseForge App** (Standalone & Overwolf): https://www.curseforge.com/download/app
* **WowUp** (supports Wago, GitHub Releases, WoWInterface, and CurseForge): https://wowup.io/
* **Wago App:** https://addons.wago.io/app
* **Minion** (WoWInterface): https://minion.mmoui.com/

### Manual Install
If you download the AddOn directly from a repository, unzip the downloaded archive and place the `ZPownage` folder and its contents inside your World of Warcraft AddOns folder (`_retail_\Interface\AddOns` for Retail or `_forever_\Interface\AddOns` for Forever). Restart World of Warcraft (or type `/reload` if you are already in-game and replacing an existing version) to load the addon.
