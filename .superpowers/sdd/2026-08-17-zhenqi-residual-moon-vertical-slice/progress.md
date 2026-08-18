# SDD ledger — plan: docs/superpowers/plans/2026-08-17-zhenqi-residual-moon-vertical-slice.md

## Workspace

- Worktree: `D:/Game_Project/.worktrees/feature-zhenqi-vertical-slice`
- Branch: `feature/zhenqi-vertical-slice`
- Merge base: `d1a7570`
- Baseline: no Godot project or test suite exists; Task 1 creates both.

## Pre-flight interface scan

| Tasks sharing files or interfaces | Producer → consumer | Finding / ruling |
| --- | --- | --- |
| 1 → 2–10, 12 | `TestFramework`, `run_all_tests.gd`, `GameState` → all domain/UI tests and save state | Clean. Later tasks append test registration only; they do not replace runner semantics. |
| 2 → 3 | `AbilityData`, `ItemData`, `GameSave` → combat state | Clean. Task 2 defines the enums and typed fields used by Task 3. |
| 2 → 4–5 | item data and save model → equipment, recipes and loot | Clean. Rarity and slot definitions are declared before probability and set logic. |
| 2 → 6 | six ability Resources → player and HUD | Clean. Task 6 receives the exact form and Q/E/R contract from Task 2. |
| 2 → 10 | versioned `GameSave` → persistence | Clean. Task 10 owns serialization, not the save model. |
| 3 → 6–7 | `PlayerCombatState` → player execution and combat resolver | Clean. Form, cooldown and energy remain owned by Task 3. |
| 4 → 5 | equipment slot/recipe constraints → loot policy | Clean. Loot returns only allowed slots; crafting owns melee-weapons. |
| 4 → 6, 9 | calculated stat dictionary → player/HUD and inventory/altar | Clean. Task 4 is sole source of set aggregation. |
| 4 → 10 | `GameSave` equipment/material fields → JSON save | Clean. Task 10 serializes existing fields without changing their meaning. |
| 5 → 7–8 | `LootService` → enemy death and level rewards | Clean. RNG is injected in Task 5 and scene code consumes only produced drops. |
| 6 → 7–8 | player signals and playable actor → enemy hits and level assembly | Clean. Task 6 emits combat intent; Task 7 resolves it; Task 8 only wires scenes. |
| 7 → 8 | `Enemy.died`, `BossRedYan.phase_changed` → level director | Clean. Task 8 consumes signals and owns encounter progression. |
| 8 → 9 | active altar/checkpoint and progression events → UI panels | Clean. Task 9 renders state rather than changing checkpoint rules. |
| 9 → 10 | `GameState.save` mutations → persistence UI | Clean. Task 10 persists the same authoritative `GameState.save`. |
| 11 → 6–9, 12 | visual/audio assets → existing scenes and export | Clean. Task 11 assigns assets only after functional scenes exist. |
| 12 → 1–11 | complete project and test runner → release verification | Clean. Task 12 modifies only export/docs and runs existing tests. |
| 2–10 (shared test registry) | each task's `test_*.gd` → `tests/run_all_tests.gd` | Clean. Add each test script once in deterministic task order; never reorder previously registered tests. |

## Task status

- Task 1: pending
- Task 2: pending
- Task 3: pending
- Task 4: pending
- Task 5: pending
- Task 6: pending
- Task 7: pending
- Task 8: pending
- Task 9: pending
- Task 10: pending
- Task 11: pending
- Task 12: pending

## Execution record

- Task 1: fix round 1/5 (1 addressed, 0 open — incorrect dodge/form keycodes corrected; commits `339539b..38aa681`)
- Task 1: complete (commits `d1a7570..38aa681`, review clean)
- Ruling: install or locate a Godot 4 executable before the next runtime test gate — the required headless tests and Web export cannot be evidenced without it — cost if wrong: a local tool install or project-local binary adds setup footprint, but preserves the verified Web-delivery requirement.
- Task 1: fix round 2/5 (1 addressed, 0 open — standalone headless runner now preloads its framework and exits through `SceneTree.quit`; commit `b5a1a12`)
- Task 1: complete (commits `d1a7570..b5a1a12`, review clean; Godot 4.7.1 native suite: 0 failures)
- Ruling: `GameSave.equipped` uses the five canonical slot keys `melee_weapon`, `ranged_artifact`, `armor`, `bell`, and `boots`; the Task 10 illustrative `weapon` key is corrected to `melee_weapon` because the specification defines five named slots — cost if wrong: later save migrations must map an alternate legacy key.
- Task 2: minor (deferred): content test exercises two ability resources and equipment-map size rather than all resource IDs and canonical keys; implementation contract is verified in the task diff and later inventory tests will cover slot usage.
- Task 2: complete (commits `b5a1a12..325c143`, review clean)
- Task 3: minor (deferred): add regression coverage proving rejected casts leave both energy and cooldown state unchanged; implementation ordering already enforces this.
- Task 3: complete (commits `325c143..d03af41`, review clean)
- Task 4: fix round 1/5 (3 addressed, 0 open — seal-offer persistence, craft-only melee classification, and guaranteed-finisher crit metadata; commit `266ff66`)
- Task 4: complete (commits `d03af41..266ff66`, review clean)
- Task 5: minor (deferred): add explicit green/blue Boss branches and a white-melee common-catalog candidate to deterministic tests; filters already enforce the contract.
- Task 5: complete (commits `266ff66..8c2b23e`, review clean)
- Task 6: fix round 1/5 (2 addressed, 0 open — functional projectile/hitbox effects and effective basic-melee recovery; commit `f751007`)
- Task 6: complete (commits `8c2b23e..f751007`, review clean; manual input check deferred until the level scene exists)
- Task 7: fix round 1/5 (3 addressed, 0 open — control/interrupt wiring, concrete enemy/projectile scenes, and visible telegraphs; commit `1be6c7c`)
- Task 7: fix round 2/5 (1 addressed, 0 open — resolve Hurtbox collisions to combat-owner roots; commit `ebe8c68`)
- Task 7: minor (deferred): target resolution accepts an ancestor with any single combat method rather than all methods; current enemy contract makes this safe.
- Task 7: complete (commits `f751007..ebe8c68`, review clean)
- Task 8: fix round 1/5 (3 addressed, 0 open — scene seal removal, save-persistent cleanses, and common-loot routing; commit `bfd355c`)
- Task 8: complete (commits `ebe8c68..bfd355c`, review clean)
- Task 9: fix round 1/5 (3 addressed, 0 open — interactive equip/seal controls, nine unique milestone seals, gameplay/HUD stat propagation; commit `011d78b`)
- Task 9: fix round 2/5 (2 addressed, 0 open — queued multi-level offers and HUD signal binding; commit `c92bffe`)
- Task 9: fix round 3/5 (1 addressed, 0 open — director validates active seal selections; commit `a3a0b1f`)
- Task 9: fix round 4/5 (1 addressed, 0 open — active offers reset/surface on save switch; commit `6eb38ca`)
- Task 9: fix round 5/5 (1 addressed, 0 open — cleansed seals rebuild on save switch; commit `bc36c93`)
- Task 9: complete (commits `bfd355c..bc36c93`, review clean)
- Task 10: fix round 1/5 (4 addressed, 0 open — automatic restore, defensive decoding, validated import, safe failed-load behavior; commit `a87d331`)
- Task 10: fix round 2/5 (1 addressed, 0 open — persisted invalid saves record warnings; commit `02dd9f0`)
- Task 10: complete (commits `bc36c93..02dd9f0`, review clean; browser reload verification deferred to Web export)
- Task 11: fix round 1/5 (4 addressed, 0 open — distinct combat clips, valid enemy/Boss states, phase-skip music mix, confirmed hit/control cues; commit `33188cb`)
- Task 11: minor (deferred): generated art remains high-resolution pixel-art masters rather than hand-packed exact 24×24/16×16 source atlases; runtime nearest filtering and explicit regions preserve readability.
- Task 11: complete (commits `02dd9f0..33188cb`, review clean)
- Task 12: fix round 1/5 (3 addressed, 0 open — bundled CJK font, interactive Chromium workflow, full HTTP status checks; commit `b2a33bb`)
- Task 12: complete (commits `33188cb..b2a33bb`, review clean)
- Final release-fix wave: implemented real enemy/Boss attacks and checkpoint respawn; live growth/equipment/set combat stats; runtime white loot and guaranteed first-clear craft/two-piece rewards; health HUD, dash, guard/counter, and ranged-basic contract; and a 7,400-unit, 15-combatant level with three wave gates, world seals/checkpoint/altar, and a two-seal Boss gate. Native suite/editor/scene boot, Web export, and Edge Chromium workflow pass. Human stopwatch validation of the 15–20 minute envelope remains outstanding.
