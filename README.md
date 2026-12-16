# Echo Warehouse

**English** | [简体中文](README.zh-CN.md)

A six-minute, two-player extraction game built in Godot. Recover a beacon from
one of two loading platforms, bring it back to the exit, and keep every surviving
teammate inside the extraction zone for five seconds. If anyone steps out, the
countdown starts over.

**[Download the Windows build](https://github.com/kxc1006/echo-warehouse/releases/latest)** · [Asset credits and QA](docs/QA.md)

![First-person animation in the training area with English HUD labels](docs/preview-en.gif)

This preview uses English labels. The Windows build uses the [original Chinese HUD](docs/weapon-handling-v0.7.gif).

## Start a run

- **Solo:** Choose the training mode to try the full loot and extraction loop.
- **Local co-op:** Open two copies of the same build. Host a session in one,
  then join in the other with the address blank (defaults to `127.0.0.1`).
  Use Alt+Tab to switch windows. If both players choose the same operator, the
  second player gets the next available one.
- **LAN:** Join using the host's local IPv4 address. Both clients should use
  version 0.7. The host listens on UDP port 28645.

## Inside the warehouse

Information is asymmetric. Echo sees recent footsteps, while Scent can trace
older movement. Share markers with your teammate and decide who will scout,
carry the beacon, and help a downed partner.

Take the west stairs in the original warehouse, then follow the cyan markings
through the upper walkway. The east stairs are in the loading area. At ground
level, choose between the sound-activated south door and the maintenance path
on the north side. Search both upstairs platforms: the beacon moves between runs.

### Cargo and persistence

Each pack has four slots. Most operators can carry 10 kg; Heavy can carry
14 kg. Cargo ranges from 1 kg shipping records to a 6 kg control core.
The beacon adds another 4 kg. Removing it brings in reinforcements.

Hold still for roughly a second to search a sealed container. Press **F**
again to take one item at a time. An interrupted search can be retried.
Drop cargo from the inventory or hand off the beacon with **B**. A downed
player drops both cargo and the beacon for teammates to recover.

Only items carried out by survivors enter the local stash. The results
screen shows this run's haul; the loadout screen shows the cumulative stash.
Two game windows on the same computer share that stash.

## Operators

| Operator | Distinctive ability |
| --- | --- |
| Echo (回声) | Nearby movement leaves cyan traces through walls. Distant vision fades. |
| Scent (嗅迹) | Hold Q to follow orange trails. Stand still and hold X for three seconds to recover. |
| Quiet (静频) | Cannot hear nearby movement. Resists stun slowdown but still experiences the flash effect. |
| Heavy (重臂) | Carries more weight and can drag a downed teammate with F. Rescue counts at extraction. |
| Dash (飞步) | Tap Q to dash right or A + Q to dash left. Unavailable while carrying the beacon. |
| Stealth (潜行) | Quieter steps. A teammate can help with the sound-activated door. |

## Controls

| Input | In-game action |
| --- | --- |
| WASD / mouse | Move / look |
| Shift / Space | Sprint / jump |
| F / G | Interact / mark |
| Tab / B | Inventory / drop beacon |
| Left / right mouse | Primary / secondary action |
| 1, 2 / R / V | Switch slots / reload / utility |
| T | Cycle equipment in the training range |
| Esc / click | Release / capture mouse |
| F10 | Return to the menu |

## Development

Version 0.7 adds articulated first-person hands, gloves, sleeves, and interruptible
equipment animations. Version 0.6 introduced new industrial materials, range
lighting, and resettable targets with visual feedback.

Open `project.godot` in **Godot 4.7.2 Standard**, wait for asset import, and
press F5. The project uses Forward+, includes shaders and source textures,
and synthesizes sound effects at runtime.

Pass smoke-test flags after Godot's `--` separator. Set `ECHO_TEST_STASH`
to a separate temporary directory for persistence tests. For a two-client
check, launch the host before the client.

```sh
godot --path . -- --smoke-solo
godot --path . -- --smoke-host
# In a second terminal:
godot --path . -- --smoke-client
```

Other checks: `--smoke-handling`, `--smoke-range`, `--smoke-ai`,
`--smoke-roles`, `--smoke-weapons`, and `--smoke-cargo`.
