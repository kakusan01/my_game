# Normal First-Clear Pacing Model

The release acceptance target is 900–1,200 seconds (15–20 minutes) for a normal first clear. `FirstClearPacingModel` derives a deterministic estimate from the shipped `residual_moon_shrine.tscn`; it is not a claim that an automated bot played the level in real time.

## Live scene inputs

| Input | Shipped value | How it is read |
| --- | ---: | --- |
| Enemy health | 936 HP | Sum of `max_health` for all 15 `Enemy` nodes, including Red Yan |
| Gated waves | 3 | Distinct non-empty enemy `encounter_id` values |
| Progression gates | 4 | Three `encounter_gate` nodes plus the two-seal `boss_progression_gate` |
| World interactions | 4 | Two seals, the checkpoint, and the craft altar |
| Enemy roles | 5 | Three common archetypes, the shield elite, and the Boss |
| Boss phases | 3 | Red Yan's three health phases |
| Route span | 6,704 units | Player start X to Red Yan X |
| Seal decisions | 3 | The specified level 3/6/9 choice milestones |

## Normal-first-clear assumptions

- Effective sustained damage is 6 HP/s. A new player has 10 base melee damage but spends most encounter time approaching, dodging, recovering energy, switching form, and reading telegraphs; this is deliberately lower than uninterrupted training-dummy DPS.
- Effective route progress is 70 units/s, 25% of the 280-unit/s run speed, to account for stopping at enemies, reading signposts, and checking the route. Combat itself is counted separately.
- Each gated wave gets 30 seconds for composition recognition, target order, and post-wave loot/recovery. Each physical gate transition gets 20 seconds and each required world interaction gets 25 seconds.
- Learning each of the five enemy roles gets 25 seconds. Adapting to each Red Yan phase gets another 45 seconds.
- Each of the three seal choices gets 30 seconds. A 90-second allowance covers one normal death/checkpoint return or equivalent recovery/menu time.

## Derived acceptance

| Component | Seconds |
| --- | ---: |
| Combat health (`936 / 6`) | 156.0 |
| Route (`6,704 / 70`) | 95.8 |
| Three wave tactics | 90.0 |
| Four gate transitions | 80.0 |
| Four world interactions | 100.0 |
| Five roles plus three Boss phases | 260.0 |
| Three seal decisions | 90.0 |
| Recovery/retry allowance | 90.0 |
| **Expected normal first clear** | **961.8 (16:02)** |

`tests/test_final_release_fix.gd` reads those inputs from the live scene, asserts the result stays in `[900, 1200]`, and proves health affects the estimate by adding 60 HP and expecting 10 additional seconds. This makes encounter, health, mechanic, or gate changes visible as pacing changes instead of accepting a raw enemy count.

The current scene meets the envelope without changing enemy health or route content. A future human stopwatch run should calibrate the assumptions, but it is supplemental evidence rather than the only acceptance gate.
