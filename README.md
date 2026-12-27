# ATLAS Linux server patch · 560.3 compatibility

[Download the patcher](https://raw.githubusercontent.com/atlasmoddev/linux-atlas-patch/refs/heads/patch/linux-560.3/atlas_patch.py) · [SHA-256](atlas_patch.py.sha256) · [Download source ZIP](https://github.com/atlasmoddev/linux-atlas-patch/archive/refs/heads/patch/linux-560.3.zip)

## About

This experimental patch brings the **native Linux x86-64 ATLAS dedicated server 557.6 (revision 129360)** closer to the **Windows 560.3 server**. It runs without Wine and requires no changes to the game client.

Steam shipped the two server revisions together. Linux 557.6 lacks three voice entries that Windows 560.3 includes in its network tables. Their absence shifts the positions of other character fields and player commands. The patch restores those entries and adds the corresponding voice handlers.

The patcher creates a second executable beside the Steam original. The underlying server remains Linux 557.6. Review [what changed](#what-changed), [known issues](#known-issues) and the [roadmap](#roadmap) before upgrading.

**Before applying the patch**, save and stop the server. Back up the world, grid configuration, mods and Redis data together. Use an isolated grid before deploying to production.

Already have Steam's Linux server installed? [Skip to the patch](#apply-the-patch).

## Install the Linux server from Steam

These commands target 64-bit Ubuntu or Debian on x86-64. Allow about 33 GiB for the server files plus space for updates, saves and backups. Run SteamCMD and the patcher as the unprivileged account that owns the server. Only the system package step uses sudo.

~~~bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl tar gzip lib32gcc-s1 lib32stdc++6 python3
~~~

For a fresh install, choose two empty directories. If you already have SteamCMD, use your existing steamcmd.sh path and skip downloading it again.

~~~bash
export STEAMCMD="$HOME/steamcmd"
export ATLAS="$HOME/atlas-server"
mkdir -p "$STEAMCMD" "$ATLAS"
curl -fSL https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz \
  -o "$STEAMCMD/steamcmd_linux.tar.gz" &&
  tar -xzf "$STEAMCMD/steamcmd_linux.tar.gz" -C "$STEAMCMD"
~~~

Install the [ATLAS Dedicated Server](https://steamdb.info/app/1006030/depots/) with SteamCMD. The server app ID is **1006030**. Run this from a Linux host and set the installation directory before logging in.

~~~bash
"$STEAMCMD/steamcmd.sh" +force_install_dir "$ATLAS" +login anonymous \
  +app_update 1006030 validate +quit
ls -lh "$ATLAS/ShooterGame/Binaries/Linux/ShooterGameServer"
~~~

Wait for SteamCMD to report success. The Linux binary should be 95,077,424 bytes. This installs the server files. You still need a working grid and database before hosting players. See the [SteamCMD guide](https://developer.valvesoftware.com/wiki/SteamCMD), [Linux installation notes](https://community.hetzner.com/tutorials/install-steamcmd/) and [ATLAS server setup guide](https://steamcommunity.com/sharedfiles/filedetails/?id=1613526276).

## Apply the patch

Use Python 3.8 or newer on Linux. No Python packages, compiler or network access are needed once you have the script. Set ATLAS to the directory that contains ShooterGame. Use a separate directory for the patcher.

~~~bash
export ATLAS="$HOME/atlas-server"
PATCH_DIR="$HOME/atlas-patch-560.3"
mkdir -p "$PATCH_DIR"
cd "$PATCH_DIR" || exit 1
curl -fSL https://raw.githubusercontent.com/atlasmoddev/linux-atlas-patch/refs/heads/patch/linux-560.3/atlas_patch.py \
  -o atlas_patch.py &&
  echo '61ecc47d38a5ccd753405318c989f27c5814f48e2d2b455a86af02a2304abf76  atlas_patch.py' | sha256sum -c -
~~~

Continue only if the checksum prints **OK**. If you downloaded the source ZIP, run the next commands in its extracted directory after checking the script with `sha256sum -c atlas_patch.py.sha256`. Review [the script](atlas_patch.py) before running it.

~~~bash
python3 atlas_patch.py check "$ATLAS" &&
  python3 atlas_patch.py apply "$ATLAS" &&
  python3 atlas_patch.py verify "$ATLAS"
~~~

| Under `ShooterGame/Binaries/Linux/` | Role |
|---|---|
| `ShooterGameServer` | Original Steam executable, unchanged |
| `ShooterGameServer-560.3` | Patched copy, executable by the account that created it |

`check` verifies the input without writing. `apply` checks the input and the generated output, then publishes the new file using a hard link in the same directory. It needs roughly 91 MiB of free disk plus working memory. Running it again leaves an identical output alone. A different output, a symlink at either file or an unknown input stops installation. `verify` checks both files.

## Start the patched server

1. For a new grid, export the map and configuration with the [ATLAS Server Grid Editor](https://github.com/GrapeshotGames/ServerGridEditor). Place `ServerGrid.json`, `ServerGrid.ServerOnly.json` and the exported `ServerGrid/` map assets under `ShooterGame/`. Configure your own grid addresses, ports and private Redis connections. Start Redis before the grid.
2. Check the native dependencies with the same library paths your service uses.

~~~bash
ldd "$ATLAS/ShooterGame/Binaries/Linux/ShooterGameServer" | grep 'not found'
~~~

3. Resolve missing libraries before launch. The original server can require legacy dependencies such as `libssl.so.1.0.0`, `libcrypto.so.1.0.0` and `libprotobuf.so.10`. The patch supplies no runtime libraries. Use a compatible isolated runtime. Do not point an old library name at an incompatible newer version.
4. In your existing launch script or service, change only the executable path to `$ATLAS/ShooterGame/Binaries/Linux/ShooterGameServer-560.3`. Use an absolute path in a service definition. Keep your working directory, map URL, grid coordinates, library paths and arguments. If your launcher requires the original filename, use a separate installation and keep an untouched Steam installation for rollback.
5. Start the grid and confirm that it advertises version 560.3.

The patched executable writes a short binary record to standard output during initialization. If your console expects plain text, redirect stdout to a separate file and use the normal ATLAS log for text.

## Roll back or update

**Upgrade from an earlier patch.** Older builds could crash when dispatching a voice request. Save and stop the server, then move the previous `ShooterGameServer-560.3` to a separate backup location. [Download and apply the current patch](#apply-the-patch) to the original Steam executable. The patcher refuses to overwrite a different build. Run `verify` before restarting. Both builds advertise 560.3, so the server browser cannot confirm the upgrade.

**Roll back to the Steam original.** Stop the patched process after saving. Point the launcher back to `ShooterGameServer` and start the original server. Switching executables does not undo changes to saves or Redis. Restore the matched backup if necessary.

After a Steam update, repeat `check` before using any patched copy. Steam validation can restore stock files while leaving the separately named executable behind. If the stock digest changes, stop using this patch. If the destination already contains a different file, keep it separately and investigate before retrying.

## What changed

| Area | Current Linux patch |
|---|---|
| Version | Reports 560.3 to clients and the server browser. |
| Replication | Registers `bIsWhispering`, `ServerSetWhispering` and `ServerSetYelling` in the Windows 560.3 order. |
| Native handlers | Aligns both voice functions so the Linux engine calls them directly. An odd function address would select a virtual method instead. |
| Voice | Sends whisper updates when the flag changes. On each server update, the player controller copies its yell state to the living character. |
| Stamina | When the yell flag is set, the existing code charges 10 stamina if the start cost is due and 2 per second while active. Losing the controller clears the flag and resets the start cost. |
| Shutdown | Lets the game loop finish its current tick after an authenticated RCON `DoExit` request and removes the forced abort from normal shutdown. |

## Known Issues

### Yelling may cost no stamina

The server can receive extended-range speech while the character's yell flag stays off. In this state, neither the initial 10 stamina nor the ongoing 2 per second is charged. The voice channel and the `ServerSetYelling` request follow separate paths. We observed extended-range speech without a matching request reaching the handler. The cause is still open.

### Steam-enabled servers can crash during shutdown

The game can exit with `SIGSEGV` (signal 11) after acknowledging an authenticated RCON `DoExit`. The crash has occurred after players disconnected and the world saved successfully. An RCON reply alone does not confirm a clean exit.

Before stopping the server, run `SaveWorld` and confirm the world file was updated. After `DoExit`, check the process exit status and server logs. Keep a matched backup of the world and Redis data.

## Roadmap

- [x] Copy the controller's yell state to the character during [`AShooterPlayerController::TickActor`](src/voice_state.S).
- [x] Use that flag in [`AShooterCharacter::Tick`](atlas_patch.py) and remove the old voice-mode fallback.
- [ ] Resolve the [missing yell state](#yelling-may-cost-no-stamina) and match Windows stamina behavior when yelling starts, stops and resumes.
- [ ] Fix the [shutdown crash](#steam-enabled-servers-can-crash-during-shutdown) so Steam-enabled servers exit cleanly after `DoExit`.

## Verify or rebuild

The [assembly guide](src/README.md) explains each source file, follows a voice request through the server and shows how to run the offline tests.

The supported input came from Steam build `11353410`, content depot `1006031`, manifest `5719442813699473730`. The patcher checks these SHA-256 digests even when Python optimizations are enabled.

~~~text
d3d730c0f6c5b3ed1b08e39c89360a6b08248cae6b25fc9ad5b6e31470c7e52f  ShooterGameServer
fef13eecd3073b88d7c709ddd0aea5ef66928616cbd318edd144808a88ea205d  ShooterGameServer-560.3
~~~

Maintainers can reproduce the embedded machine code and symbol addresses from the [assembly](src/registration.S) with GNU binutils on Linux x86-64. From the repository root, run `python3 -B src/build.py` to compare the assembled code with the patcher.

After editing the assembly, run `python3 -B src/build.py --write` to regenerate the embedded section. Review the new executable digest before changing the expected value. Regenerate the installer checksum with `sha256sum atlas_patch.py > atlas_patch.py.sha256` and update the download example before publication.

The patch code uses the repository's [GNU GPL v3 license](LICENSE). Obtain ATLAS separately through Steam. This is an unofficial community project.
