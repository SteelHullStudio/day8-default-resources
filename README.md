# Day8 default resources

The default resources and ready-made settings for a [Day8](https://day8.steelhullstudio.nl) server.
Day8 is a platform for modded 7 Days to Die servers. Copy this repository next to your 7 Days to Die
dedicated server as the starting point for your own.

**More about it:** https://day8.steelhullstudio.nl/resources/r/3-day8-default-resources. Each resource has its own page too: [d8-admin](https://day8.steelhullstudio.nl/resources/r/15-d8-admin) · [d8-pausemenu](https://day8.steelhullstudio.nl/resources/r/16-d8-pausemenu) · [d8-loadscreen](https://day8.steelhullstudio.nl/resources/r/5-d8-loadscreen) · [d8-welcome](https://day8.steelhullstudio.nl/resources/r/18-d8-welcome) · [d8-queue](https://day8.steelhullstudio.nl/resources/r/17-d8-queue) · [d8-bare-1000](https://day8.steelhullstudio.nl/resources/r/4-d8-bare-1000-bare-gamemode) · [d8-blank](https://day8.steelhullstudio.nl/resources/r/19-d8-blank-blank-gamemode) · [d8-vanilla](https://day8.steelhullstudio.nl/resources/r/20-d8-vanilla-vanilla-gamemode).

## Presets
Pick one, copy it to `day8.cfg` next to the server executable, and change it as you like:

| Preset | What players get |
|---|---|
| [`presets/bare.cfg`](presets/bare.cfg) | The map and nothing else: no zombies, animals or traders, no HUD, no inventory windows, one spawn point. A clean start for your own framework or gamemode. |
| [`presets/default.cfg`](presets/default.cfg) | A normal 7 Days to Die server: the game's own systems, plus the Day8 default resources. |

Gamemodes and frameworks go on top of one of these. Outpost Roleplay (ORP), for example, starts from the
bare preset and brings its own HUD and systems.

## Default resources (`resources/[d8]`)
| Resource | What it does |
|---|---|
| `d8-welcome` | Welcome message and `/help`. Change the texts in its `config.lua`, or set one in day8.cfg: `d8-welcome.Welcome "..."`. |
| `d8-loadscreen` | The Day8 loading screen as an HTML page (`html/`): server name, progress, tips. The reference example for your own loading screen. |
| `d8-queue` | A queue for a full server. Waiting players see their place in line on the loading screen; priority by permission (`add_ace group.vip queue.priority.vip allow`), slots kept for priority, and players who crashed come back at the front. Set `Slots` to the players you want in the world and `sv_maxclients` higher (Slots plus the places to wait). `/queue` shows the line to admins. Needs Day8Core 0.7.100+. |
| `d8-pausemenu` | The pause menu as an HTML page: resume, settings, buttons from other resources, quit to desktop. The reference example for your own pause menu. |
| `d8-admin` | The in-game admin menu for staff (key F6 or `/admin`): the players online, go to, bring, spectate, heal, revive, freeze, message, kill, give items to one player or everyone (`/giveitem <player | all> <item> [amount] [quality]`, also from the console, and an Items page), kick and ban, and for yourself fly, noclip, god mode, invisible and player names on the map. Who may do what is set with aces (`d8admin.use`, `d8admin.kick`, ...); game admins may do everything. What staff does is written to the audit log of Day8's admin panel when that is on. Needs Day8Core 0.7.142. |

## Game modes (`resources/[gamemodes]`)
A Day8 server without a game mode resource is a bare map (`blank`). Ensure one of these, or make your own with
`day8 new my-mode --template gamemode` (Day8Core 0.7.6+).
| Resource | What it does |
|---|---|
| `d8-vanilla` | 7 Days to Die as the base game plays: zombies, animals, traders, the game HUD and menus. The default preset ensures it. |
| `d8-blank` | A bare map: no zombies, animals or traders. The base for frameworks such as Outpost Roleplay. |

Single systems can still be switched in day8.cfg (`day8_traders false`) or from Lua (`SetWorldSystem('zombies', true)`).

Resource names starting with `d8-` are reserved for official Day8 resources.

## Settings
See the presets for every `day8_*` setting. The API reference for writing resources:
https://day8.steelhullstudio.nl/docs/api/

## License
MIT, see [LICENSE](LICENSE). Change and use these files freely, also on closed servers.
