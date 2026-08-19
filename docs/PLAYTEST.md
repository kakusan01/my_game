# Release Playtest Record

## Final release-fix verification — 2026-08-18

Engine: Godot 4.7.1-stable (`a13da4feb`). Browser: Microsoft Edge / Chromium `151.0.4129.86`, driven headlessly through Playwright at 1280×720.

| Check | Result | Evidence |
| --- | --- | --- |
| Full Godot regression suite | PASS | `--headless --path . --script res://tests/run_all_tests.gd` exited 0 and printed `0 failures`. Expected malformed-save warnings and pre-existing shutdown leak diagnostics remain. |
| Editor/import parse | PASS | `--headless --editor --path . --quit` exited 0 with no script or scene parse failure. |
| Main scene boot | PASS | `--headless --scene res://scenes/residual_moon_shrine.tscn --quit-after 3` exited 0. |
| Export-script safety | PASS | `pwsh -File tests/test_export_web.ps1`. |
| Web release export | PASS | `scripts/export_web.ps1` produced the ignored `build/web/index.html` release. |
| Chromium launch/HTTP/console | PASS | Every document/subresource was 2xx, with 0 console errors, 0 page errors, and 0 request failures. |
| Browser keyboard interaction | PASS | Playwright dispatched D/A/K/J/Space/Q/E/R/Shift/Q/E/R/I and captured 17 distinct frames. Visual inspection confirmed movement/attack changes, enemy damage reflected as `生命 93 / 100`, form HUD changes, and the run menu. |
| Inventory/equipment UI | PASS | I opened the normal run inventory/save menu; an imported owned blade was equipped and verified through exported save JSON. |
| Browser persistence/backup | PASS | Save persisted to IndexedDB, survived reload, and export/import round-tripped exactly. |

The focused `test_final_release_fix.gd` regression covers normal-enemy and all-phase Boss damage, level/equipment combat stats, exact melee-form reduction, dash, guard/counter, death reset, runtime white loot, guaranteed first-clear crafting/set provision, health HUD support, world interaction nodes, encounter counts, wave gates, Boss seal gate, and early-level XP availability.

## Playable level structure

The release scene now contains 15 combatants: three gated common-enemy waves, a rift-contract elite, and Red Yan. The route spans 7,400 world units and is gated by wave clears, two in-world seal pedestals, a checkpoint, a craft altar, and a two-seal Boss gate. Fourteen pre-Boss/elite kills at 50 XP, two 75-XP seal events, and the 150-XP Boss expose the level 3/6/9 seal milestones within a first clear.

The deterministic [normal first-clear pacing model](FIRST_CLEAR_PACING.md) reads the live scene's 936 enemy HP, three waves, four progression gates, four world interactions, five combat roles, three Boss phases, and 6,704-unit start-to-Boss span. With documented normal-new-player mechanics and decision assumptions it derives 961.8 seconds (16:02), inside the required 900–1,200-second envelope. The regression also proves that changing live enemy health changes the estimate.

World interactions use F. I opens inventory and save operations during a normal run. The craft altar opens crafting, inventory, and save panels in-world. Global seal/checkpoint/death debug buttons were removed.

## Automated commands

```powershell
& 'C:\Users\16054\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.1-stable_win64_console.exe' --headless --path . --script res://tests/run_all_tests.gd
```

Expected: exit code 0 and `0 failures`.

```powershell
pwsh -File scripts/export_web.ps1 -GodotPath 'C:\path\to\Godot_v4.7.1-stable_win64_console.exe'
python -m http.server 8765 --bind 127.0.0.1 --directory build/web
$env:ZHENQI_WEB_URL = 'http://127.0.0.1:8765/index.html'
python tests/test_web_release.py
```

Expected output includes `launch=PASS`, `console_errors=0`, `non_2xx_http_responses=0`, `run_inventory_save_ui=PASS`, `inventory_equip_ui=PASS`, `local_persistence_reload=PASS`, and `save_export_import=PASS`.

## Honest remaining concerns

- The objective live-content model derives a 16:02 normal first clear; a human stopwatch run remains desirable for calibration but is not yet available.
- Energy-backed ranged casts, Boss completion, first-clear crafting, and set activation are regression-covered, but the Chromium pass did not complete the whole level by hand.
- Godot's standalone test runner still logs RID/ObjectDB/resource shutdown leaks despite returning `0 failures` and exit 0.
