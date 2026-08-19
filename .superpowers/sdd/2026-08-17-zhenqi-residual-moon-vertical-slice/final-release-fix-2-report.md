# Final Release Fix 2 Report

## Status

DONE_WITH_CONCERNS

## Important findings resolved

- Player progression now recalculates maximum health while preserving current health and clamping it only when the maximum falls. Repeated `GameState.set_save` publications no longer heal a damaged player; regression coverage exercises the real save signal path, repeated publications, and downward clamping.
- Selecting the `potion_heal_speed` progression seal now applies a 20% live recovery bonus through `Player.recover_health`, the path used by checkpoint and altar recovery. The regression compares an unsealed 10-point recovery with the sealed 12-point result; the residual-moon equipment bonus remains independently applied and stackable.
- `PlayerCombatEffect` now carries `EffectOrigin.BASIC_ATTACK` or `EffectOrigin.ACTIVE_SKILL`. Only active ranged-skill projectiles report `on_ranged_skill_effective_hit`; ranged basics no longer activate the residual-moon five-piece guard. The live-effect regression verifies both projectile paths and the resulting 100 versus 75 incoming damage.
- Added `FirstClearPacingModel` and `docs/FIRST_CLEAR_PACING.md`. The model reads the shipped scene's 936 enemy HP, three encounter waves, four progression gates, four interactions, five enemy roles, three Boss phases, and 6,704-unit start-to-Boss span. Documented normal-first-clear combat, traversal, learning, interaction, choice, and recovery assumptions derive 961.8 seconds (16:02), within the required 900–1,200 seconds. A mutation assertion proves 60 extra HP adds 10 seconds at the documented 6 HP/s sustained rate. The live scene required no pacing-content changes.

## Verification

- TDD red run: five expected failures reproduced the repeated heal, unused recovery seal, ranged-basic guard trigger, and missing pacing model.
- Godot full suite: exit 0, `0 failures` after the final code and test changes.
- Godot editor/import parse: exit 0.
- Main scene three-second headless boot: exit 0.
- Export safety regression: PASS.
- Web release export: PASS.
- Edge/Chromium 151.0.4129.86: PASS; 0 console errors, 0 page/request failures, all HTTP responses accepted, 17 distinct gameplay frames, run inventory/save UI, equipment, IndexedDB reload, and save export/import verified.
- Manual spec/standards diff review: no remaining scoped finding. The standard review was performed locally because this round explicitly prohibited spawning review agents.

## Concerns

- The objective live-content pacing model supplies deterministic acceptance, but its assumptions still merit calibration with a future human stopwatch first clear.
- The browser smoke does not complete the Boss/craft/set loop by hand; native regressions cover those paths.
- The native suite continues to print pre-existing RID/ObjectDB/resource shutdown leak diagnostics despite `0 failures` and exit 0.
- Godot-generated untracked `.gd.uid` files were present before this round; they remain intentionally outside this commit, including the newly generated pacing-model UID, consistent with the branch's current tracking state.
