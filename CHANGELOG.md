#### ZPownage Versions

#### v3.1.2
* Maintenance release to test the new automated multi-platform packaging and publishing pipeline (CurseForge, Wago Addons, WoWInterface, and GitHub Releases).

#### v3.1.1
* Fixed **Reset Session (PvP / PvE)** in the Stats tab and `/zp stats reset session [pvp|pve]` not clearing the active kill streak (Current Life & Mini Streak HUD), which previously caused the next kill to carry the old streak into the new session's Highest Killing Spree.
* Moved Retail and Forever into the same package. The code was basically the same between the two packages. When I started down the road of supporting Forever, I assumed there would be differences in the WoW API.

#### v3.1.0
* Added **Kill Type Filters** (`Player Kills (PvP)` and `Non-Player Kills (PvE)`) in the General settings tab to independently control which target types are tracked and announced.
* Separated **PvP and PvE tracking & stats**: streaks, multi-kills, session stats, all-time personal records, `"NEW PVP BEST!"` / `"NEW PVE BEST!"` banner callouts, and `/reload` streak persistence are now tracked independently for Player (PvP) and Non-Player (PvE) kills.
* Added **Player (PvP)** and **Non-Player (PvE)** category tabs and per-category reset/chat actions to the **Stats** tab, and expanded `/zp stats`, `/zp stats reset`, and `/zp stats reset session` to accept optional `pvp` or `pve` arguments.
* Added **Boss Kill** announcements (`BOSS SLAIN!` banner with boss encounter name subtext via `ENCOUNTER_END`), complete with Unreal Tournament and Duke Nukem audio, a dedicated toggle in **Event Announcements**, and a preview option in the **Display** tab. Boss Kills fire independently of the Non-Player Kills filter.
* Added optional **pet killing blow tracking** (`Credit pet killing blows` toggle in Kill & Streak Tracking) using a `UNIT_DIED` + pet target fallback with `PARTY_KILL` deduplication for classes like Hunter and Warlock.
* Updated the **Mini Streak HUD** to show a `PvP` or `PvE` category prefix and added right-click support (when unlocked) to open the Settings window.

#### v3.0.0
* Added a new standalone, movable, tabbed Settings window (`/zp`) with a live sound and banner previewer.
* Added a "What's New" update popup for returning users on major releases, with an option to open Settings or disable future update popups (`/zp whatsnew`).
* Added account-wide settings (`ZPownage_AccountSettings`) with an optional per-character override profile.
* Added animated, tier-colored achievement banners with customizable font size, display duration, draggable positioning (`/zp move`), and an audio channel selector (`Master`, `SFX`, `Dialog`, `Ambience`).
* Added an optional movable Mini Streak HUD (`/zp hud`) displaying current streak, personal best, and a multi-kill countdown bar.
* Added personal records and session stats tracking (`/zp stats`) with "NEW PERSONAL BEST!" banners.
* Added granular content filters (Battlegrounds, Arenas, Dungeons/Delves, Raids, Open World) and per-event announcement toggles.
* Added configurable multi-kill window duration (2s–8s) and a toggle for preserving streaks across zone changes and `/reload`.
* Refactored sound packs into a pluggable registry (`ZPownage_SoundPacks.lua`) and migrated internal globals into the private addon namespace.
* Fixed multi-kill brag counts showing `"1 kills"`, aligned the multi-kill debounce timer with the multi-kill window, fixed swapped Ultra Kill and Monster Kill tiers, and raised banner frame strata so it renders above other UI elements.

#### v2.0.4
* Fixed SavedVariables initialization typo for Arena/Battleground only mode.
* Fixed achievement queue overlap when multiple achievements trigger back-to-back.
* Fixed multi-kill timer so higher multi-kills properly supersede lower ones.
* Registered `PLAYER_ENTERING_BATTLEGROUND` so "Prepare for Battle!" triggers on battleground entry.
* Synced settings UI checkbox when toggling `/zp pvp` and added defensive `canaccessvalue` check.

#### v2.0.3
Updating for WOW patch v12.0.1. No code changes.

#### v2.0.2
Updating for WOW patch v12.0.0.
Midnight has brought about several changes to this addon. Due to new API combat restrictions, this addon can no longer track kills by player, or send messages in chat channels. For the time being, bragging is limited to emotes, and kills are tracked at the party level.

#### v1.5.8 
Updating for WOW patch v11.2.0. No code changes.
Testing didn't uncover any bugs. If you find any, please report: https://github.com/zxeltor/zpownage/issues

#### v1.5.7
I missed replacing "ThinBorderTemplate" with "InsetFrameTemplate" for one of the config frames.

#### v1.5.6
Fixing a bug from previous version. Looks like the frame template "ThinBorderTemplate" was removed from the UI in game version v11.1.7. This was affecting the config UI for the AddOn.
I replaced "ThinBorderTemplate" with "InsetFrameTemplate"

#### v1.5.5
Updating for new WOW patch v11.1.7. No code changes.

#### v1.5.4
Updating for new WOW patch v11.1.0. No code changes.

#### v1.5.3
Updating for new WOW patch v11.0.7. No code changes.

#### v1.5.2
Updating for new WOW patch v11.0.5. No code changes.

#### v1.5.1
Updating for new WOW patch v11.0.2. No code changes.

#### v1.5.0
Updating for new WOW patch v11.0.0.
Made changes to how the setting UI for the AddOn was being registered and displayed.

#### v1.4.11
Updating for new WOW patch v10.2.7. No code changes.

#### v1.4.10
Updating for new WOW patch v10.2.6. No code changes.

#### v1.4.9
Updating for new WOW patch v10.2.5. No code changes.

#### v1.4.8
Updating for new WOW patch v10.2.0. No code changes.

#### v1.4.7
Updating for new WOW patch v10.1.7. No code changes.

#### v1.4.6
Updating for new WOW patch v10.1.5

#### v1.4.5
Updating for new WOW patch v10.1.0

#### v1.4.4
Updating for new WOW patch v10.0.7

#### v1.4.3
Updating for new WOW patch v10.0.5

#### v1.4.2
Updating for new WOW patch v10.0.2

#### v1.4.1
* Testing new release build with my webhook to Curseforge. No code changes.

#### v1.4.0
* Updating for new WOW patch v10.0.0
* Option UI under Interface/Addons was broken. Had to replace a couple frame templates removed by Blizzard.

#### v1.3.6
Updating for new WOW patch v9.2.7

#### v1.3.5
Updating for new WOW patch v9.2.5

#### v1.3.4
Updating for new WOW patch v9.2

#### v1.3.3
Updating for new WOW patch v9.1.5

#### v1.3.2
No code changes. Updating the readme.

#### v1.3.1
* Refactored some code
* Made a couple cosmetic changes to the AddOn config ui.

#### v1.3.0
* Added a feature to switch audio announcements between the Unreal Tournament Announcer, and Duke Nukem one-liners.
* Added the option of multi-kill message bragging to the following channels: Emote, Party, Raid, and Battleground.
* Updated the ZPownage settings panel in the WOW Interface/AddOn UI to reflect the other feature changes.

#### v1.2.0
* Added ability to test achievement messages from the ZPownage setting UI, and from the console with a Slash Command.
* Added more info to the readme concerning the settings UI and WOW audio settings related to achievement audio playback.

#### v1.1.0.1
* Added ZPownage AddOn settings to WOW Interface/Addon UI

#### v1.0.1
Initial release
