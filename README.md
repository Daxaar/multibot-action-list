# MultiBot Action List

A text-first WoW 3.3.5a addon for managing Playerbots through [MultiBot](https://github.com/Wishmaster117/MultiBot-Chatless) and [MultiBot Bridge](https://github.com/Daxaar/mod-multibot-bridge).

## Install and open

Copy `MultiBotActionList.lua` and `MultiBotActionList.toc` into `Interface/AddOns/MultiBotActionList`. Enable **MultiBot** and **MultiBot Action List** at character selection. Bridge-driven actions require the matching server capabilities.

- `/mbmenu` opens the menu. Use `/mbmenu <name>` to open a specific group member.
- `/mbroster` toggles the compact roster. Click its title to return to the full menu or drag it to move the roster.
- `/mbmenusettings` opens the addon settings.

## Compact roster

Each row shows a class-coloured name and a role inferred from bridge-reported combat strategies. The icons open bags, preview eligible discard candidates, and open the bot's quests. The bag badge shows free slots from the last successful scan.

In `/mbmenusettings`, set the health bar width (64–240) and height (14–48) in UI units. Press Enter or leave the field to apply it to the open roster. Defaults are 104 × 22. **Show level next to roster role** adds the current level, for example `(D:20)`. These preferences are saved per character.

| Roster and bag space | Per-bot quest shortcut |
| --- | --- |
| ![Compact roster with free bag slots](docs/screenshots/compact-roster.png) | ![Quest shortcut on the compact roster](docs/screenshots/quest-shortcut.png) |

Hover over the bone icon to preview the next discard candidate. Left-click discards the lowest vendor-value grey stack, with an eligible white stack as fallback. Right-click discards all eligible grey stacks. Standard Wrath profession tools and quest items are protected. Discards ask for confirmation by default. The full character selection screen has a **Confirm item discard** checkbox. Successful deletes report the item, quantity, and vendor values in chat.

![Item preview on the discard icon](docs/screenshots/discard-preview.png)

## Full menu and commands

The full menu provides inventory, quests, spellbook, specialization choices, and movement and combat commands. The Commands screen also has a compact view.

![Full character menu](docs/screenshots/action-menu.png)

| Commands | Compact commands |
| --- | --- |
| ![Full party commands](docs/screenshots/commands.png) | ![Compact party commands](docs/screenshots/compact-commands.png) |

## Compact roster automation (0.2.8)

Open `/mbmenusettings` or Interface > AddOns > MultiBot Action List. Automatically open the compact roster when a bridge-recognized bot joins your party/raid or after reload. Drag its title to save its position across the account; compact commands and the full menu each have separate shared positions (0.2.9). The first existing per-character roster location is migrated automatically. Closing it manually prevents automatic reopening until a new bot joins. Keep compact roster and commands open together (enabled by default) to use the Commands button or `/mbcommands` without hiding the roster. Both options may be disabled independently.

### Your character in the compact roster

Enable **Show my character first in the compact roster** in `/mbmenusettings` on each character you want to show. Use `/mbroster` to open it while solo or in a player-only group. Automatic opening still requires a bot. Your row uses the same health display, opens your own bags and quest log, and applies the same discard and confirmation rules to your own carried bags. Discard deletes items permanently.
