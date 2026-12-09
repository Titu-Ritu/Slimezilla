# Slimezilla

A Roblox game about a growing slime. Players absorb toys and objects, bank them in their lab and grow big enough to take on bigger worlds, all while avoiding the Guardians. It's built in Luau, with about 26,000 lines across 98 scripts.

[![Watch the Slimezilla gameplay video](https://img.youtube.com/vi/AWjfGtwmjN8/maxresdefault.jpg)](https://www.youtube.com/watch?v=AWjfGtwmjN8)

*Click the image to watch the gameplay video on YouTube.*

## Features

- **Server-authoritative absorption:** 15 times a second, the server checks which objects overlap each slime, applying size ratio, reach and rate limits. A client can never absorb something too far away or too big.
- **Eleven worlds:** Bedroom, Kitchen, Backyard, Town, City, Toy Store, Theme Park, Dino Island, Candy Planet, Space and a central Lab Plaza, each with its own objects and spawn rules
- **Guardian AI:** one shared state machine (Patrol → Alerted → Chasing → Searching → GivingUp → Caught) with pathfinding, hiding spots, chase time limits and grace windows for fairness. An Attention Meter fills as players cause trouble.
- **Treasures by rarity:** rare items run away from the player, and legendary items have to be held to absorb
- **Economy and progression:** upgrades, a shop, training stats (strength and speed), rebirths with permanent multipliers, and a collection book that rewards finding every toy in a world
- **Leaderboards:** in-server and all-time boards (richest, biggest, most toys) backed by OrderedDataStores
- **Game feel:** a drain-based return-home mechanic, slime visuals and squash effects, pickup feedback, toasts and a full UI kit

## Architecture

| Area | Location |
|---|---|
| Absorption rules | `ServerScriptService/Server/AbsorbManager.luau` |
| Guardian AI and behaviours | `ServerScriptService/Server/Guardians/` |
| World definitions | `ServerScriptService/Server/Worlds/` |
| Lab, shop, rebirths and data | `ServerScriptService/Server/` (`LabManager`, `ShopManager`, `RebirthManager`, `DataManager`) |
| Leaderboards | `ServerScriptService/Server/LeaderboardManager.luau` |
| Client controllers | `StarterPlayer/StarterPlayerScripts/Client/Controllers/` |
| Economy and tuning | `ReplicatedStorage/Shared/Config/` |

## Repository Structure

The `src/` folder mirrors the game's Explorer hierarchy in Roblox Studio. File suffixes show where each script runs:

| Suffix | Roblox class | Runs on |
|---|---|---|
| `.server.luau` | Script | Server |
| `.client.luau` | LocalScript | Each player's client |
| `.luau` | ModuleScript | Wherever it is required |

When a folder has the same name as a script (for example `Renderer25D/` next to `Renderer25D.client.luau`), it holds that script's child modules.

**Technologies:** Luau, Roblox Studio, DataStoreService, OrderedDataStores, PathfindingService
