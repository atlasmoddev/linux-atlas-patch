# ATLAS Linux server patch · 560.3 compatibility

[Download the patcher](https://raw.githubusercontent.com/atlasmoddev/linux-atlas-patch/refs/heads/patch/linux-560.3/atlas_patch.py) · [SHA-256](atlas_patch.py.sha256) · [Download source ZIP](https://github.com/atlasmoddev/linux-atlas-patch/archive/refs/heads/patch/linux-560.3.zip)

## About

This community patch helps server owners host ATLAS for **560.3 Windows clients** using the **native Linux x86-64 dedicated server 557.6, revision 129360**. It runs without Wine or client mods. You supply the Steam installation. The patcher creates a second executable beside the original so you can switch back.

Steam shipped different Linux and Windows server revisions in the same download. The Linux build lacks three voice entries, which shifts the positions of other character fields and player commands in the game's network tables.

We tested the same character save with 90% head hair on three servers. With only the Linux version number changed, the client displayed −99% for both hair values and the player could not harvest. On both the Windows server under Wine and an earlier Linux build with corrected network tables, the player saw full hair on arrival and could harvest. We tested each build once with that save. Whether the two symptoms share a cause is still open.

The patch also changes voice handling and fixes two shutdown crashes seen in tests. It remains experimental. See [what changed](#what-changed) and the [roadmap](#roadmap) for the limits of current testing.

**Start on a test grid.** Save and stop the server first. Back up the world, grid configuration, mods and Redis data together. Keep your test world and database isolated from production. The patcher itself only reads and writes executable files.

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
  echo '3547955e6e62d5526e867a25fd6a2ea467bc17bde0b4c661cfd00522de71a8d1  atlas_patch.py' | sha256sum -c -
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

## Start a test grid

1. For a new grid, export the map and configuration with the [ATLAS Server Grid Editor](https://github.com/GrapeshotGames/ServerGridEditor). Place `ServerGrid.json`, `ServerGrid.ServerOnly.json` and the exported `ServerGrid/` map assets under `ShooterGame/`. Configure your own grid addresses, ports and private Redis connections. Start Redis before the grid.
2. Check the native dependencies with the same library paths your service uses.

~~~bash
ldd "$ATLAS/ShooterGame/Binaries/Linux/ShooterGameServer" | grep 'not found'
~~~

3. Resolve missing libraries before launch. The original server can require legacy dependencies such as `libssl.so.1.0.0`, `libcrypto.so.1.0.0` and `libprotobuf.so.10`. The patch supplies no runtime libraries. Use a compatible isolated runtime. Do not point an old library name at an incompatible newer version.
4. In your existing launch script or service, change only the executable path to `$ATLAS/ShooterGame/Binaries/Linux/ShooterGameServer-560.3`. Use an absolute path in a service definition. Keep your working directory, map URL, grid coordinates, library paths and arguments. If your launcher requires the original filename, use a separate test installation and keep an untouched Steam installation for rollback.
5. Start one test grid. Verify it lists as 560.3, then reconnect with an existing character. Check both hair values before moving, harvest by hand and equip a tool. With a second player, test whisper and yell range, stamina use and recovery. After everyone disconnects, save explicitly with `SaveWorld`, confirm the save, stop and test a reload.

The tested executable writes a short binary replication diagnostic to standard output during initialization. If your console expects plain text, redirect stdout to a separate file and use the normal ATLAS log for text. No packet capture, monitoring service or RCON configuration is installed.

## Roll back or update

Stop the patched process after saving. Point the launcher back to `ShooterGameServer` and start the original server. Switching executables does not undo changes to saves or Redis. Restore the matched backup if necessary.

After a Steam update, repeat `check` before using any patched copy. Steam validation can restore stock files while leaving the separately named executable behind. If the stock digest changes, stop using this patch. If the destination already contains a different file, keep it separately and investigate before retrying.

## What changed

| Area | Changes and evidence |
|---|---|
| Version | Reports 560.3. The underlying Linux code is still 557.6. |
| Replication | Adds `bIsWhispering`, `ServerSetWhispering` and `ServerSetYelling`. The measured character, player controller and weapon registration lists matched the Windows reference. |
| Voice | Applies whisper state changes and uses the controller's yell state for the existing stamina logic. Before a yell request it retains the original voice-mode check. |
| Shutdown | Requests normal loop termination on the ordinary shutdown path and defers authenticated RCON `DoExit` until the loop can exit. Empty server tests passed after an explicit save. |

The packaged script reproduced the tested executable byte for byte. A player connected to the combined build. Full Windows gameplay parity remains unverified.

## Roadmap

### Next patch priorities

- [ ] **Reliable reconnects.** Compare the field identifiers sent at login on Windows, patched Linux and Linux with the original registrations. Correct any remaining mismatch so both hair values match the save before the player takes an action.
- [ ] **First harvest and tool use.** Trace when the server confirms loading and accepts the first attack. Check that players can equip a tool and gather resources on the first attempt, even if hair loads late. Verify the inventory change after each harvest.
- [ ] **Proximity voice.** Compare whisper, normal speech and yelling with two players at fixed distances. Correct any differences in who hears each speaker, when stamina drains and whether it recovers after release or reconnect.
- [ ] **Clean console output.** Make the binary startup diagnostic opt-in so normal server logs stay readable. Keep the replication checks available for troubleshooting.

### Before wider deployment

- [ ] Test a fresh SteamCMD install, launch under the new filename and roll back to the original executable.
- [ ] Repeat save, shutdown and reload after multiplayer sessions. Verify character and inventory persistence after both RCON `DoExit` and SIGINT.
- [ ] Test long sessions, Workshop mods and transfers between grids. Check that characters, inventories and ships arrive intact.

### Longer-term research

Investigate why one Linux server reached its 6 GiB memory limit, then measure memory use per grid under comparable player loads. Profile server tick time, replication and physics before choosing optimizations. GPU acceleration for PhysX is exploratory. It depends on engine support and must preserve movement, collision and harvesting behavior.

## Verify or rebuild

The supported input came from Steam build `11353410`, content depot `1006031`, manifest `5719442813699473730`. The patcher checks these SHA-256 digests even when Python optimizations are enabled.

~~~text
d3d730c0f6c5b3ed1b08e39c89360a6b08248cae6b25fc9ad5b6e31470c7e52f  ShooterGameServer
33f87614b59956692c42b6c5f80d335810a5f512408c8cd4cab7b0ca0fee18ab  ShooterGameServer-560.3
~~~

For maintainers, the [assembly](src/registration.S) and [build script](src/build.py) reproduce the embedded code and symbol addresses with GNU binutils on Linux x86-64. The build check runs 56 synthetic voice cases with stand-ins for engine calls. From the repository root, run the following with Python and binutils installed. The optional integration test copies the Steam binary into a temporary directory and never launches the server.

~~~bash
python3 -B src/build.py
python3 -B -m unittest -v
ATLAS_STOCK="$ATLAS/ShooterGame/Binaries/Linux/ShooterGameServer" python3 -B -m unittest -v
~~~

`python3 -B src/build.py --write` regenerates the embedded section after source edits. Any changed executable requires a new reviewed output digest and new game tests. Regenerate the installer checksum with `sha256sum atlas_patch.py > atlas_patch.py.sha256` and update the download example before publication.

The patch code uses the repository's [GNU GPL v3 license](LICENSE). Obtain ATLAS separately through Steam. This is an unofficial community project.
