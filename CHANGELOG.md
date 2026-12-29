# Changelog

What changed in the catalog, newest first. Short on purpose: one line per seed change,
written for an operator, naming the seed and its new version.

Add the entry in the same change that bumps a seed's `version:`. Heading format is
`## <date>`; the publish workflow copies the three newest entries into the GitHub
release notes.

## 2026-12-28

- **dune-awakening 0.24.3**: The On-demand maps add-on no longer fills the disk. It wrote every poll from the director, about one a second, to `volumes/igwo-probe/data/requests.jsonl` and to its console for as long as it ran. It now logs each kind of poll once per start and counts the rest in one console line every ten minutes; map starts, stops and refused requests are still logged in full. The file is kept under 5 MB with one older copy, and a larger one is cut to its newest 2.5 MB at the next start.
- **dune-awakening 0.24.2**: The certificate behind on-demand maps lasts ten years instead of 30 days, and its expiry is shown in the console at every start. A certificate made before this keeps its old expiry, and maps may stop starting once it passes: to renew, stop the services server, delete `tls.crt` and `tls.key` in `volumes/igwo-probe/data`, rebuild it on this version, copy the new `tls.crt` over `volumes/director/conf/igwo/ca.crt`, and restart. The add-on is now called On-demand maps (IGWO) rather than an experiment.
- **satisfactory 1.1.1**: The server's API port (TCP, the same number as the game port) is reachable by players again. It was marked as a web port, which Yggdrasil keeps private to the node, so after a rebuild the game's Server Manager could not add, claim or manage the server. Rebuild an existing server to take it; its port numbers do not change. Claim a new server promptly, since the first player to connect sets its admin password. Not yet checked with a game client.

## 2026-12-16

- **ark-survival-ascended 5.16.0**: A player's EOS id is now recorded when they join, shown beside their name in the player lists, and kept on the new Players -> Known players page with the servers they have played on. ASA never tells a server a Steam ID, so an operator attaches one there by hand. Needs Yggdrasil 0.134.0 or newer: update the control plane before installing this.

## 2026-12-15 (2)

- **ark-survival-ascended 5.15.1**: The admin lists are plain text again, ids separated by commas with no spaces, like the mod list. The chip-style box added in 5.15.0 refused a second id and, had it accepted one, would have written it into the admin file with a leading space, so only the first admin would have worked. A list saved under 5.15.0 needs no change.

## 2026-12-15

- **ark-survival-ascended 5.15.0**: An Admins group in Settings. Add players by their EOS id and they can use admin commands without the admin password. On a cluster's page the list is shared by every map; each server can add its own extra admins on top, and the server's admin file (`AllowedCheaterAccountIDs.txt`) holds both. Removing an id revokes admin on the next start. Saving rebuilds the server, as any setting does. Written from the ARK wiki, not yet run against a live server: the file's name and folder are the wiki's, and it is not known whether the game reads it at start or on each join.

## 2026-12-10 (2)

- **dune-awakening 0.24.1**: A battlegroup whose build carries a database schema patch no longer stops at the database step. Funcom's updater failed with `schema "ygg" does not exist` as soon as the Market add-on had put its tables in the game's database; the step now sets the market's schema aside while the update runs and restores it after, so the market's settings and price list survive. Written from the failing log, not yet run against the image.

## 2026-12-10

- **dune-awakening 0.24.0**: Start order made explicit and complete: the database is up and its schema applied, then both RabbitMQ brokers, then the text router, then the director and gateway, then every map. The brokers now wait for the database step, and Overmap, Arrakeen, Harko Village and the Deep Desert wait for all of them (they had waited only for the game, which is not in the services server's pod, so nothing ordered them). The text router and gateway still wait for "started", not "healthy". With yggd 0.133.0 the services server lists Required services, Maps and Add-ons separately.

## 2026-12-06 (5)

- **satisfactory 1.1.0**: Admin tools and an Admin tab over the server's own HTTPS API: the factory's status (session, players, tier, tick rate, paused), Save game, Run a console command and Shut down; the Admin tab shows the numbers and saves; the fleet card shows how many are on. Generate an API token in the game's Server Manager console (`server.GenerateAPIToken`) and paste it under Admin tools in Settings, and allow the seed's API on its Access page for the Admin tab. Needs yggd 0.128.0.

## 2026-12-06 (4)

- **unturned 1.1.0**: Admin tools and an Admin tab, sent to the server's console: players online with Kick and Ban, Say, Save world, Make it day or night, and Unban. Allow the seed's console on its Access page for the Admin tab. Needs yggd 0.123.0.

## 2026-12-06 (3)

- **vintage-story 2.3.0**: Admin tools and an Admin tab, sent to the server's console: players online with Kick and Ban, how many are on, Announce, Save world and Unban; the Admin tab shows players online, slots, ticks per second and uptime. Allow the seed's console on its Access page for the Admin tab. The Overview puts the players first. Needs yggd 0.123.0.

## 2026-12-06 (2)

- **minecraft-bedrock 4.2.0**: Admin tools and an Admin tab, sent to the server's console: how many are online, Say, Kick, Set time of day, Set weather, Make or remove an operator, and the allowlist; the Admin tab lists who is on with Kick and Make operator. Allow the seed's console on its Access page for the Admin tab. The Overview puts the players first. Needs yggd 0.123.0.

## 2026-12-06

- **palworld 1.5.0**: Admin tools and an Admin tab over Palworld's REST API, which replaces its deprecated RCON: players online with Kick and Ban, the game's status (players, FPS, in-game days), Announce, Save world, Unban and Shut down. Enable REST API is now on by default (its port stays on the node's loopback) and the admin password is generated for new servers; an existing server needs Enable REST API ticked and a rebuild. Allow the seed's API on its Access page for the Admin tab. Needs yggd 0.127.0.

## 2026-12-05 (13)

- **ark-survival-evolved 1.8.0**: The same Admin tab ARK Survival Ascended gained in 5.14.0: who is on with Kick and Ban, and Save world, Broadcast, Send chat and Set time of day buttons, over RCON. Allow the seed's RCON on its Access page first. The Overview puts the players first, and a standalone server's fleet card shows how many are online. Needs yggd 0.123.0.

## 2026-12-05 (12)

- **ark-survival-ascended 5.14.1**: The Admin tab's player table reads Player and EOS ID rather than name and id.

## 2026-12-05 (11)

- **ark-survival-ascended 5.14.0**: A new Admin tab on each server: who is on, with Kick and Ban beside each player, and buttons to save the world, broadcast, post in chat and set the time of day, all over RCON. Allow the seed's RCON on its Access page first. The Overview puts the players first, and a standalone server's fleet card shows how many are online. Needs yggd 0.123.0.

## 2026-12-05 (10)

- **dune-awakening 0.23.0**: Two new cluster tabs, Battlegroup (map servers, who is on, players per map) and Characters (every character's Solari and XP, and the items in the world). The cluster's and the services server's Overviews put the battlegroup and who is on at the top, and a standalone server's fleet card shows how many are online. Needs yggd 0.125.0.

## 2026-12-05 (9)

- **dune-awakening 0.22.0**: The Market add-on's schedule is a seed trigger instead of a shell loop in its container: restock and buy back every interval set in the Market tool, while auto is on. Allow the seed's access on its Access page to turn it on; the Market tool's buttons work either way. Needs yggd 0.121.0.

## 2026-12-05 (8)

- **dune-awakening 0.21.2**: Market settings saves numbers again. A number field (buyback percentage, multiplier, stacks, interval) failed with "failed to encode args", because the statement expected text where Yggdrasil binds a number.

## 2026-12-05 (7)

- **dune-awakening 0.21.1**: The market re-lists a stack a player has bought. It counted the sale record the game keeps as a listing still on sale, so a bought stack never came back. Verified live that the game picks up the market's listings and players can buy them.

## 2026-12-05 (6)

- **dune-awakening 0.21.0**: A Market add-on for the services server keeps the in-game Exchange stocked with the CHOAM broker's sell orders. It uses a price list of about 3,700 items and grades, taken from RedBlink's self-hosting console Market Bot (MIT licence), and restocks every 15 minutes, re-listing only what players bought. It can also buy back players' listings priced under a set percentage, which is off by default. The Market tool on the Tools tab shows each exchange and offers Restock now, Buy back now, Market settings (price multiplier, stacks, interval, buyback, exchanges; no rebuild needed), Stock item and Clear. An exchange is stocked once a player has opened one of its terminals.

## 2026-12-05 (5)

- **dune-awakening 0.20.0**: A Map chat tool lists the map servers with players on them; Say puts a message in a map server's map chat, from a character you pick (who need not be online).

## 2026-12-05 (4)

- **dune-awakening 0.19.1**: Award XP verified live, and its description now says the game applies the battlegroup's experience rates to an award (at an all-sources rate of 2, an award of 1000 adds 2000).

## 2026-12-05 (3)

- **dune-awakening 0.19.0**: Award XP on Players online gives an online character experience toward their level, and the Characters list shows each character's total XP.

## 2026-12-05 (2)

- **dune-awakening 0.18.1**: Whisper no longer asks for a name to show the message under: the game ignores it and always shows the sending character's own name (verified live). Send from a character named for the job, such as GM; it need not be online.

## 2026-12-05 (1)

- **dune-awakening 0.18.0**: Two new actions on Players online. Teleport to… moves a character to where another character on the same map server was last saved, picked from the list. Whisper sends a private chat message from a character you pick, shown under a name you choose (Admin by default). Needs Yggdrasil 0.117; an older control plane skips the whole seed.

## 2026-12-04 (10)

- **dune-awakening 0.17.2**: Stop map is now Restart map, which is what it does: the map's players are disconnected and, while anyone still needs the map, the director starts it again straight away. A map nobody needs is scaled down by the director on its own.

## 2026-12-04 (9)

- **dune-awakening 0.17.1**: Stop map no longer strands the map. Stopping an on-demand map from the Tools tab left it holding its partition, so the director never started it again and anyone travelling there waited in the queue indefinitely; it now clears the map exactly as the director's own scale-down does. Rebuild the services server to take it (which also frees a map stopped under 0.17.0).

## 2026-12-04 (8)

- **dune-awakening 0.17.0**: On-demand maps start. With the IGWO probe add-on running and the director pointed at it, every map the director asks for (travelling to a testing station, a dungeon, a story instance) runs in its own container on the services server, on one of the reserved port pairs, and is listed by a new Maps started on demand tool, where Stop map ends one. The probe remembers which maps were wanted across its own restarts. Needs Yggdrasil 0.116 and the services server's node agent updated to it; an older control plane skips the whole seed.

## 2026-12-04 (7)

- **dune-awakening 0.16.1**: Spawn vehicle works: it named the vehicle by its blueprint path, which the game does not recognise, and now sends the vehicle's own name. Adds the T6 Polar variants of the sandbike, buggy and every ornithopter, and the water container vehicle; an ornithopter now appears further off and above the ground.

## 2026-12-04 (6)

- **dune-awakening 0.16.0**: Admin commands on the Players online tool, sent to the game the way dune-admin sends them and acting at once on an online character: spawn a vehicle beside them (every ornithopter, sandbike, buggy, treadwheel, sandcrawler and tank variant), give an item, refill water, set unspent skill points, kick, and reset progression. A new Announcements tool shows a message on every player's screen and starts or cancels a shutdown countdown. Needs Yggdrasil 0.115 and the services server's node agent updated to it; an older control plane skips the whole seed.

## 2026-12-04 (5)

- **dune-awakening 0.15.1**: The Director tab (dune-admin) loads: its port now reaches the 8080 dune-admin listens on, where it reached an empty port and showed a blank page (a 502). Rebuild the services server to apply.

## 2026-12-04 (4)

- **dune-awakening 0.15.0**: The battlegroup's players are counted: who is online is read from the game's own records every minute, so fleet cards, the battlegroup's Players tile and the Players page show them (each Sietch's Hagga Basin and Polar Sink players on that Sietch, everyone else on the services server), and an automatic update waits for them to log off. A Players online tool lists them with their map. Needs Yggdrasil 0.114 to count them; an older control plane shows the tool only.

## 2026-12-04 (3)

- **dune-awakening 0.14.0**: A Battlegroup board on the battlegroup's Overview: every map server running (each Sietch's Hagga Basin and Polar Sink, the Overmap, the social hubs and the Deep Desert) with its partition, who is on it, whether it is up and the build it runs, refreshed every minute. It is also on the Tools tab. Needs Yggdrasil 0.113 to show on the Overview; an older control plane shows it on the Tools tab only.

## 2026-12-04 (2)

- **dune-awakening 0.13.1**: The Polar Sink, the Overmap, Arrakeen, Harko Village and the Deep Desert now use the battlegroup's game settings instead of the game's defaults (they read the same settings files the Hagga Basin does). Rebuild all members to pick it up. Needs Yggdrasil 0.111; an older control plane runs them on defaults as before.

## 2026-12-04

- **dune-awakening 0.13.0**: Runs Funcom's 1.6 build (27097813). The containers move to its 2196818 images, so a battlegroup updated to 1.6 no longer keeps running the 1.5 images. Every Sietch now also runs its own Polar Sink, the new frozen survival map, the way it runs its own Hagga Basin. New settings: Cold buildup, and one base limit for every map with Bases per player. Director config updated to Funcom's (The Facility and the Shipwreck event added as on-demand maps). Rebuild all members from the battlegroup's page to pick it up; the game is not downloaded again. The Polar Sink uses the game's default settings for now, like the shared maps.

## 2026-12-03

- **ark-survival-ascended 5.13.1**, **ark-survival-evolved 1.7.1**: Session name, Max players and Admin password show labels and a short description instead of their raw names. Nothing else changes; no rebuild needed.

## 2026-12-02 (2)

- **ark-survival-ascended 5.13.0**: a server with Mod ids set no longer exits with code 3 on every start (the mods were downloaded into game files that are read-only). A cluster's maps now keep one shared copy of the mods, in the cluster's volume, and start one at a time so the first finishes downloading or updating them before the next starts; a server outside a cluster keeps its own. Mods are not backed up. Rebuild the servers to pick it up (the game is not downloaded again). Needs Yggdrasil 0.108; starting one at a time needs the node's agent updated too.

## 2026-12-02

- **ark-survival-ascended 5.12.0**: Mod ids and Passive mod ids (CurseForge ids, loaded and updated at start), and Map now accepts a typed name so a mod map can be run. New launch options: who can join (PC only, PC and Xbox, PC and PlayStation), allow list only, block single-player transfers, flyers in caves, no wild babies, save backups to keep, and the memory use that triggers a restart. All are off or unset by default, so existing servers start as before. The flag spellings come from the ARK wiki and have not been run against a live server.

## 2026-12-01

- **dune-awakening 0.12.0**: Give item suggests item template ids as you type, taken from the items already in the world, and a new Items in the world tool lists them with their counts. An id nobody owns yet can still be typed. Needs Yggdrasil 0.96; an older control plane cannot load this version.

## 2026-11-30 (3)

- **palworld 1.4.0**: RCON tools on the server's Tools tab: players online with Kick and Ban, and Broadcast, Save world, Server info and Unban. Needs Enable RCON and an admin password. Needs Yggdrasil 0.92.
- **ark-survival-ascended 5.11.0**, **ark-survival-evolved 1.7.0**: RCON tools on the server's Tools tab: players online with Kick and Ban, and Send chat, Broadcast, Save world, Set time of day, Unban and Wipe wild dinos. Needs Yggdrasil 0.92.

## 2026-11-30 (2)

- **dune-awakening 0.11.0**: a Characters tool on the battlegroup's Tools tab: every character with its status and Solari, and per character Grant Solari, Remove Solari, View inventory and Give item (offline characters only). Needs Yggdrasil 0.92.

## 2026-11-30

- **dune-awakening 0.10.2**: the IGWO probe experiment answers as an operator would: a battlegroup whose 30 on-demand maps each have a scale resource, logging whenever the director asks for one to be started or stopped (nothing is started). The director keeps its own database login when an operator answers. Still off by default.

## 2026-11-29 (6)

- **dune-awakening 0.10.1**: an experiment, off by default: an optional IGWO probe add-on and an igwo_probe switch that point the director at a stand-in for Funcom's Kubernetes operator and log what it asks for, toward starting the on-demand maps.

## 2026-11-29 (5)

- **dune-awakening 0.10.0**: a battlegroup's services (database, brokers, director, gateway, chat, shared maps) run on a server of their own, so each Sietch, the first included, can be restarted or rebuilt without taking the battlegroup down. A new cluster creates "<cluster> services" itself; an existing one keeps its services on its host until converted from the cluster's page. Needs Yggdrasil 0.91.

## 2026-11-29 (4)

- **dune-awakening 0.9.0**: Arrakeen, Harko Village and the Deep Desert run permanently on the battlegroup's host and show on the cluster's page beside the Sietches; the Overmap and Arrakeen are no longer optional. Ports for the 30 maps Funcom's director starts on demand are reserved on the host (60 ports); nothing starts them yet. Needs Yggdrasil 0.90.

## 2026-11-29 (3)

- **dune-awakening 0.8.0**: one server per Sietch. Put a battlegroup's servers in a cluster: the first is the host and runs everything the battlegroup shares plus the first Sietch, each later one adds a Sietch with its own name, password, settings, console and players. Needs Yggdrasil 0.89 and agents at protocol 22. Replaces 0.7.1's experimental Sietch 2 add-on.

## 2026-11-29 (2)

- **dune-awakening 0.7.1**: fixes 0.7.0's rebuild failing with "permission denied" (the map server takes ownership of its Saved folder, so the settings files are now kept beside it and copied in at start). Also an experimental second Sietch. Set "Sietches" to 2 and turn on the Sietch 2 add-on to run another copy of the Hagga Basin in the same battlegroup, with its own map server and ports.

## 2026-11-29

- **dune-awakening 0.7.0**: server settings. Rates (mining, crafting, experience, Landsraad), combat, survival, sandstorms and sandworms, building and PvP, plus the Sietch's name, are now on the server's Settings page, written into the game's own UserSettings files from Funcom's templates. Defaults match Funcom's, so nothing changes until you change a setting.

## 2026-11-28 (12)

- **dune-awakening 0.6.5**: the Director panel add-on moves to dune-admin 0.49.5, the first release that reads the current game's database schema; 0.48.2 could not load player data. Rebuilding downloads the game files again beside the running server.

## 2026-11-28 (11)

- **dune-awakening 0.6.4**: the Director panel add-on is configured: it connects to the battlegroup's database instead of waiting on its own setup wizard, and keeps its data across rebuilds. Start, stop and logs stay in Yggdrasil; its broker features stay off (the game broker's certificate is self-signed).

## 2026-11-28 (10)

- **dune-awakening 0.6.3**: the map servers connect to the message brokers (they were given the broker addresses in a form they ignore), so the sietch is published under the battlegroup in the in-game server browser.

## 2026-11-28 (9)

- **dune-awakening 0.6.2**: the text router connects to the battlegroup's database instead of a version-named one that does not exist, so it starts and both message brokers accept logins.

## 2026-11-28 (8)

- **dune-awakening 0.6.1**: rebuilding from 0.5.0 or 0.6.0 reuses the server's game files instead of downloading them again; the Director panel add-on starts from wherever its program was unpacked.

## 2026-11-28 (7)

- **dune-awakening 0.6.0**: built to match Funcom's own setup scripts. The battlegroup ID's suffix is six letters (Funcom refuses a digit); a new step fills the world partitions from Funcom's template, so the map servers stop looping on "no partition definition"; the game broker serves TLS and both brokers authenticate through the text router, which no longer crashes at start; the director gets Funcom's director.ini; the gateway tells players where the game broker is; the map servers listen on their allocated ports; the Director panel add-on can find its program. Needs yggd 0.85.0.

## 2026-11-28 (6)

- **dune-awakening 0.5.0**: the battlegroup ID is derived from the Funcom token (`sh-<HostId>-<suffix>`, as Funcom's own setup does) instead of a typed "unique server name", which Funcom refused; Region is now one of Funcom's five named regions (an existing `us-east` becomes North America). Needs yggd 0.84.0.

## 2026-11-28 (5)

- **dune-awakening 0.4.5**: each map server is given its map first on the command line, so the game no longer mistakes the RabbitMQ host name for the map to load and crash.

## 2026-11-28 (4)

- **dune-awakening 0.4.4**: the battlegroup director and the map servers are told the database's name, instead of the director looking for a version-named database that is never created.

## 2026-11-28 (3)

- **dune-awakening 0.4.3**: the map servers start through the image's own launcher (/home/dune/run.sh), which Funcom's current build uses in place of the removed run_server.sh, with the pod address it expects set first.

## 2026-11-28 (2)

- **dune-awakening 0.4.2**: the database schema step points Funcom's tool at the PostgreSQL client already in its image and skips its own pre-update dump (the image has no pg_dump), instead of trying to install a Windows-only PostgreSQL and stopping the battlegroup from starting.

## 2026-11-28

- **dune-awakening 0.4.1**: the battlegroup images are pinned to the tag Funcom's current depot ships (2181988-0-shipping). Servers installed from today's depot failed to start because the images loaded under that tag while the seed asked for the old one. Install the update, then rebuild the server.

## 2026-11-27 (3)

- **fivem 1.6.0**: txAdmin gets a tab on the server's page, reached through Yggdrasil rather than the node's address. It needs yggdrasil 0.81.0 with a wildcard addon origin (`addon_public_url: https://*.<domain>`); without one the tab explains what to set up.

## 2026-11-27 (2)

- **fivem 1.5.0**: the Adminer add-on is gone; the bundled MariaDB is browsed from Yggdrasil's own Database tab instead, which never publishes the database. Needs yggdrasil 0.80.0, without which the server has no database tab at all.
- **dune-awakening 0.4.0**: the CloudBeaver add-on is gone, replaced the same way for its PostgreSQL. Needs yggdrasil 0.80.0.

## 2026-11-27

- **fivem 1.4.2**: stopping, restarting or rebuilding a server no longer waits 30 seconds for a console command txAdmin ignores; it signals txAdmin straight away, which shuts FXServer down itself.

## 2026-11-26 (4)

- **palworld 1.3.1**: server name, description, passwords, advertised IP, region and ban-list URL now refuse a double quote or backslash on save, instead of writing a PalWorldSettings.ini the game cannot parse. Needs yggdrasil 0.78.0.
- **euro-truck-simulator-2 1.0.1**: server name, description, welcome message, join password and login token refuse a double quote or backslash, which would break server_config.sii.
- **american-truck-simulator 1.0.1**: the same.

## 2026-11-26 (3)

- **ark-survival-ascended 5.10.0**: stopping, restarting or updating a server now saves the world first (over RCON), instead of losing play since the last autosave. Needs a server admin password and agents on yggdrasil 0.77.0.
- **ark-survival-evolved 1.6.0**: the same RCON save-and-exit on stop.

## 2026-11-26 (2)

- **core-keeper 1.0.1**: names, passwords and other free-text values with spaces or quotes no longer break the launch command.
- **counter-strike-2 1.0.2**: names, passwords and other free-text values with spaces or quotes no longer break the launch command.
- **garrys-mod 1.0.2**: names, passwords and other free-text values with spaces or quotes no longer break the launch command.
- **killing-floor-2 1.0.2**: names, passwords and other free-text values with spaces or quotes no longer break the launch command.
- **left-4-dead-2 1.2.3**: names, passwords and other free-text values with spaces or quotes no longer break the launch command.
- **mordhau 1.0.2**: names, passwords and other free-text values with spaces or quotes no longer break the launch command.
- **necesse 1.0.3**: names, passwords and other free-text values with spaces or quotes no longer break the launch command.
- **project-zomboid 1.2.1**: names, passwords and other free-text values with spaces or quotes no longer break the launch command.
- **rust 1.0.5**: names, passwords and other free-text values with spaces or quotes no longer break the launch command.
- **team-fortress-2 1.0.7**: names, passwords and other free-text values with spaces or quotes no longer break the launch command.
- **valheim 2.4.2**: names, passwords and other free-text values with spaces or quotes no longer break the launch command.
- **dune-awakening 0.3.2**: the same launch-command fix, and backups now include a pg_dump of the database beside the live files.
- **7-days-to-die 1.3.1**: a name, password or description containing `&`, `<` or quotes no longer produces an invalid serverconfig.xml.
- **empyrion 1.1.2**: a name, password or description containing quotes no longer produces an invalid dedicated.yaml.

## 2026-11-26

- **ark-survival-ascended 5.9.1**: the admin/RCON password is generated per new server instead of defaulting to "changeme". A cluster member that was only inheriting the old default now has no admin password (RCON off) until you set one.
- **ark-survival-evolved 1.5.1**: same change as ASA, and the admin password field is now masked.
- **valheim 2.4.1**: the server password is generated per new server instead of defaulting to "changeme123". Existing servers keep theirs.
- **fivem 1.4.1**: backups work again. The database dump now goes into the database volume, and the password is passed safely.
- **minecraft-java-paper 3.1.1**: backups work. The seed declares what to back up (the whole server directory).
- **minecraft-bedrock 4.1.1**: backups work, as for Paper. Archives include the server binaries that live beside the worlds.

## 2026-11-24

- **pavlov-vr 1.0.1**: the API key is optional; without one the server runs unlisted, for direct connections.
- **rising-world 1.0.0**: new seed. Native Linux (Unity) server; server.properties settings from the UI.
- **the-isle 1.0.0**: new seed. The Isle Evrima's native Linux server; Game.ini settings from the UI.
- **pavlov-vr 1.0.0**: new seed. Native Linux server; needs Yggdrasil 0.76.4's base-steamcmd and a Pavlov API key.
- **euro-truck-simulator-2 1.0.0**: new seed. Native Linux convoy server; starts with default server_packages until you upload your own.
- **american-truck-simulator 1.0.0**: new seed. Same shape as Euro Truck Simulator 2.
- **squad 1.0.1**: new seed. Native Linux server; Server.cfg settings from the UI, the rest of ServerConfig in Files.

## 2026-11-23

- **dont-starve-together 1.0.1**: new seed. Master and Caves shards in one container; needs a Klei cluster token.
- **scp-secret-laboratory 1.0.1**: new seed. Native Linux server under LocalAdmin.
- **craftopia 1.0.1**: new seed. Native Linux dedicated server; ServerSetting.ini settings from the UI.
- **avorion 1.0.0**: new seed. Native Linux dedicated server; needs Yggdrasil 0.76.1's base-steamcmd.
- **mordhau 1.0.1**: ready now waits for the real map, and the console no longer stops after startup.

## 2026-11-20

- **humanitz 1.0.0**: new seed. Native Linux dedicated server; server.ini settings from the UI.
- **mordhau 1.0.0**: new seed. Native Linux dedicated server (not the Wine build).
- **killing-floor-2 1.0.1**: new seed. Native Linux dedicated server on one shared install per node.

## 2026-11-18

- **barotrauma 1.0.0**: new seed. Native Linux dedicated server; settings are made in game or in
  serversettings.xml.
- **counter-strike-2 1.0.1**: new seed. One shared install per node; your own cfg/server.cfg runs on
  every start.
- **soulmask 1.0.1**: new seed. Native Linux dedicated server with a generated GM password.
- **arma-reforger 1.0.1**: new seed. Native Linux dedicated server; the Direct Join Code shows on the
  server's card, and the scenario field lists every base-game scenario.
- **unturned 1.0.2**: new seed. Native Linux dedicated server; the Server Code players join with
  shows on the server's card, and Stop saves the world.
- **the-front 1.0.1**: new seed, KNOWN BROKEN: the published Linux server build crashes on start
  ("Could not find SuperStruct BP_GameMode_Game_C"). Kept so it works once the developer fixes it.
- **core-keeper 1.0.0**: new seed. Native Linux dedicated server on a virtual display; the Game ID
  players join with shows on the server's card. Needs Yggdrasil 0.75.3's base-steamcmd image.
- **necesse 1.0.2**: new seed. Native Linux dedicated server on its bundled Java runtime;
  shows the running game version.
- **project-zomboid 1.2.0**: new seed. Native Linux dedicated server with a generated admin password
  and the common server.ini settings (listing, password, PvP, saving, Workshop mods, RCON).
- **satisfactory 1.0.1**: new seed. Native Linux dedicated server; claim it and set the admin
  password from the game's Server Manager. Shows the running build on the server's card.
- **runescape-dragonwilds 0.7.1**: now has its icon, logo and banner, so it no longer shows
  as a placeholder card. Every other seed already had artwork.

## 2026-11-16

- **ark-survival-ascended 5.9.0** and **ark-survival-evolved 1.5.0**: `map` and `session_name`
  are now per-server controls. A cluster never offers or stores them, so each member keeps
  its own. Needs Yggdrasil 0.74.0 or later to take effect; an older control plane ignores it.
