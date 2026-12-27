# How the ATLAS Linux patch works

This directory contains the x86-64 assembly that restores missing voice registrations in the Linux 557.6 dedicated server, plus the tools that build and test it. For installation, follow the [server guide](../README.md). The [patcher](../atlas_patch.py) already contains the assembled bytes.

The Windows 560.3 client expects a character property named `bIsWhispering` and two remote procedure calls (RPCs), `ServerSetWhispering` and `ServerSetYelling`. The engine gives network fields positions in ordered lists. Omitting an entry can shift fields that follow it, including ones unrelated to voice. The patch restores the entries in order and supplies the code that runs when a request arrives.

## File guide

| File | What it does |
| --- | --- |
| [registration.S](registration.S) | Main assembly file. Builds property and RPC descriptions, connects names to handlers and adds whisper to the lifetime replication list. Includes the next two files. |
| [voice_state.S](voice_state.S) | Reads the incoming boolean, updates the correct object and copies yell state to the living character on a server tick. |
| [lifetime.S](lifetime.S) | Checks the whisper field and writes a numeric diagnostic record about the replication list. |
| [build.py](build.py) | Assembles and links the code, checks sizes and addresses, runs synthetic tests and compares the result with the patcher. |
| [voice_fixture.py](voice_fixture.py) | Generates 40 cases for argument decoding, state changes, controller updates and resets. |
| [voice_fixture.S](voice_fixture.S) | Supplies fake characters, controllers and engine calls for those cases. Checks that nearby bytes survive each update. |
| [tick_fixture.S](tick_fixture.S) | Runs selected instructions from a locally patched Steam copy against synthetic objects. Counts stamina debits and checks dispatch, disconnection and invalid characters. |

Only the first three files contribute assembly to the installed patch. The two fixtures are standalone test programs.

## What runs at startup

The assembler uses Intel syntax. The destination comes first in a `mov` instruction. Brackets mean memory access, so `mov [rbx+0x105a],al` writes the low byte of `rax` into the controller at byte offset `0x105a`. A label such as `voice_yell` names a location in the assembled code.

1. **Declare the property.** In [registration.S](registration.S), `character` reuses space occupied by four existing boolean declarations. The `packed` macro and `make_bool` helper recreate those declarations and add `bIsWhispering`. The engine inserts each declaration at the front of the list, so construction runs in reverse order.
2. **Describe the requests.** `character_rpc` and `controller_rpc` share `voice_rpc`. A zero mask tells `make_bool` to construct a function. A second call builds its single boolean parameter. The code then links the function into its owning class.
3. **Connect names to code.** The `*_map` routines update function lookup. The `*_native` routines preserve the existing registration and register the new handler. Both handler addresses must be even because the engine uses the low bit of a member pointer to select virtual dispatch. The `.balign 2` directives enforce this rule.
4. **Enable replication.** `voice_lifetime` looks up `bIsWhispering` by name, reads its replication index and appends it only if missing. This lifetime list tells the engine which properties it can send to clients.

The separate `character_audit` routine in [lifetime.S](lifetime.S) checks the expected layout and exercises one-bit serialization on scratch bytes. It writes a binary record beginning with `ATLSLIFE` to standard output, including the observed flag byte, scratch results and index/condition pairs. It leaves the character unchanged.

## What happens when a player speaks

Both handlers in [voice_state.S](voice_state.S) enter `voice_read`. It reads either a scripted or compiled engine call frame and converts any nonzero input to 1. The two actions then take different paths.

| Action | Server behavior |
| --- | --- |
| Whisper | `whisper_arg` changes bit 0 at character offset `0x1734` and sends the property update only when the bit changes. The other bits stay intact. |
| Yell | `yell_arg` stores the request at controller offset `0x105a`. On the next authority tick, `controller_tick` resolves the weak character reference, skips a missing or dead character and copies the value to character offset `0x1735`. |
| Lose the controller | `clear_yell` clears the character's yell byte and returns to the game's existing voice reset code. This also resets the one-time stamina charge. |

The character tick tests the copied byte. When active, the existing game code charges 10 stamina if the initial charge is due, then 2 per second of simulation time. For example, a first half-second tick requests 11 stamina. Releasing the key alone does not reset the initial charge. Regeneration and gameplay modifiers can affect the displayed value.

**Known limitation.** Extended-range speech can reach the voice channel without a corresponding `ServerSetYelling` request reaching the handler. In that case the controller flag stays off and yelling may cost no stamina. The patch does not infer a request from audio traffic.

## Where the assembly fits

[build.py](build.py) links the `.character` section at `0x1ABE688`. The available region ends just before `0x1ABED9A` and holds 1,810 bytes. The current code and data use 1,731 bytes. The patcher fills the remaining space with no-operation instructions.

In [atlas_patch.py](../atlas_patch.py), `edits()` redirects selected calls and branches to the assembled labels. It also changes the reported version, the condition that enters the stamina code and the normal shutdown path. Those edits live in Python. `transform()` checks the original file, section size, handler alignment, edit boundaries and final SHA-256. All addresses and offsets here apply only to the [supported Steam build](../README.md#verify-or-rebuild).

## Verify a checkout

Run these commands from the repository root on x86-64 Linux with Python 3 and GNU binutils (`as`, `ld`, `nm` and `objcopy`). The temporary directory must allow execution of the test programs.

~~~bash
sha256sum -c atlas_patch.py.sha256
python3 -B src/build.py
python3 -B -m unittest -v
~~~

The build should report 40 synthetic checks and matching embedded code and symbols. Without a Steam executable, the two integration tests are skipped. To include them, point `ATLAS_STOCK` at the original executable. This example uses the installation directory from the server guide.

~~~bash
ATLAS_STOCK="$HOME/atlas-server/ShooterGame/Binaries/Linux/ShooterGameServer" \
  python3 -B -m unittest -v
~~~

The tests work on temporary copies. They do not start a server or connect a client. They verify what the handlers and tick code do when called. A live client is still needed to establish whether the request arrives.

After an intentional assembly change, `python3 -B src/build.py --write` replaces the generated bytes and symbol addresses in the patcher. Review the diff, verify the exact section length and output digest on a disposable copy, and update the corresponding checks and published hashes before release. Run the checks again with the original Steam executable.
