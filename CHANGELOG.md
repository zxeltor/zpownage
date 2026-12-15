#### ZPownage Versions

#### v2.0.4-forever
* Initial release for World of Warcraft: Forever (Interface 16001).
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
