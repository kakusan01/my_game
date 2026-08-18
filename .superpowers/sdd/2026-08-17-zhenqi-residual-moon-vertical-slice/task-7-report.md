# Task 7 — Damage, Enemies and Red Yan

## Delivered

- Added `CombatResolver.resolve(hit, defender, now_seconds)`, returning damage, control duration, interruption, and defeat outcomes.
- Added a reusable `Enemy` target contract: `take_damage(amount, source)`, health/defense, `Hurtbox`, death signal, controls, and archetype AI behavior for wandering souls, paper puppets, lamp wisps, and shield-window rift attendants.
- Added `BossRedYan` with the three required health phases: melee/dash pressure; ghostfire plus distorted ranged actions; and rapid alternation behind purple-black contract-rift telegraphs. Every phase transition is protected for strictly less than 0.8 seconds.
- Added scenes for the reusable enemy and Red Yan, plus coverage in the headless test suite.

## Verification

- RED: running the suite after adding the resolver test failed because `res://systems/combat_resolver.gd` did not exist.
- RED: running the suite after adding enemy/boss tests failed because their scripts did not exist.
- GREEN: `Godot_v4.7.1-stable_win64_console.exe --headless --path . --script res://tests/run_all_tests.gd` completed with `0 failures`.
- Editor parse: `Godot_v4.7.1-stable_win64_console.exe --headless --path . --editor --quit` completed without parse errors.

## Notes

- The project has no configured main scene/encounter director yet, so the requested interactive encounter check could not be performed in-editor. The boss phase and telegraph behavior are exposed through scripts and covered at the contract level.

## Fix round 1 evidence

- `AbilityData`, player effects, and the enemy target contract now pass `control_seconds` and `can_interrupt` end-to-end. `缚灵符` invokes `apply_control(1.5)` on valid targets, while `镇势` invokes `interrupt_action()` only on an enemy action inside its interruptible window.
- Added concrete inherited scenes for `wandering_soul`, `paper_puppet`, `lamp_wisp`, and `rift_contract_attendant`. Lamp wisps spawn an `Area2D` projectile with a collision shape, damage callback, movement velocity, and a 1.4-second lifetime.
- `Enemy.action_telegraphed` is now consumed by a short-lived `EnemyTelegraph` Node2D. Standard enemy colors remain blue/purple; the `contract_rift` branch renders a larger purple ring with a black inner warning.
- Headless test suite after the fix: `0 failures`.
- Headless editor parse after the fix: completed without parse errors.

## Fix round 2 evidence

- Player hit callbacks now walk from a colliding child (such as `Hurtbox: Area2D`) to the nearest ancestor implementing the combat-target contract. Self filtering covers both the player root and its children.
- Damage, control, interruption, target deduplication, and melee energy recovery all use that resolved root target.
- Added a runtime-style test that emits `area_entered` with a root-owned Hurtbox; it verifies `缚灵符` damage/control, `镇势` interruption, and repeated basic-melee recovery deduplication.
- Headless suite: `0 failures`. Headless editor parse: completed without parse errors.
