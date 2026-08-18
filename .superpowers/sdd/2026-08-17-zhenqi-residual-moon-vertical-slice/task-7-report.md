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
