# Release Playtest Record

## Automated regression

Run from the repository root:

```text
godot --headless --path . --script res://tests/run_all_tests.gd
Expected: exit code 0 and “0 failures”.
```

Actual result on 2026-08-18 with Godot 4.7.1-stable: **PASS**. The command exited 0 and printed `0 failures`. The test process also printed pre-existing Godot shutdown warnings about leaked RIDs, objects, and resources; these did not change the exit status or failure count.

The exporter safety regression also passed:

```powershell
pwsh -File tests/test_export_web.ps1
```

It verified that the script removes stale `build/web` content, preserves a neighboring `build/keep` sentinel, and invokes the `Web` release preset at `build/web/index.html`.

## Web release smoke test

Date: 2026-08-18

- Export engine: Godot 4.7.1-stable (`a13da4feb`)
- Browser: Microsoft Edge / Chromium 151.0.4129.86, headless through Playwright 1.62.0
- URL: `http://127.0.0.1:8772/index.html`, served by `python -m http.server`
- Launch and asset requests: **PASS** (canvas initialized; cache was disabled and every document/subresource response was 2xx; no failed requests)
- Browser console errors and uncaught page errors: **PASS** (0)
- CJK rendering: **PASS**. The project uses the bundled OFL-licensed `NotoSansCJKsc-Regular.subset.otf`. Screenshots show readable Chinese in the flow buttons, HUD, inventory, and save panel with no missing-glyph boxes. `test_project_boot.gd` also verifies the configured font and representative glyphs.
- Interactive inputs: **PASS for automated dispatch/rendering evidence**. Playwright sent `D, A, K, J, Space, Q, E, R, Shift, Q, E, R` to the focused game canvas and captured 16 distinct frames. The images show movement/camera change, jump, basic attack effect, dodge pose, melee skill frames, and the ranged Q/E/R bar after Shift. Ranged Q/E/R were dispatched with an empty-energy fresh character; this run does not claim that all three resource-gated casts succeeded.
- UI actions: **PASS**. Playwright clicked the gate seal and corridor altar controls, imported an owned `residual_blade`, clicked its visible inventory Equip button, and verified `equipped.melee_weapon` through the exported save JSON.
- Local persistence: **PASS**. The test cleansed `gate_seal`, saved through the in-game Save button, confirmed the versioned JSON in IndexedDB `/userfs`, reloaded the page, and confirmed the saved state was restored.
- Save export/import: **PASS**. The test exported the saved snapshot, changed the live session, pasted/imported the exported JSON, and confirmed a second export exactly matched the original snapshot.

Repeat the browser check after exporting and starting the server documented in `docs/WEB_EXPORT.md`:

```powershell
$env:ZHENQI_WEB_URL = "http://127.0.0.1:8765/index.html"
python tests/test_web_release.py
```

Expected output includes `launch=PASS`, `console_errors=0`, `non_2xx_http_responses=0`, `inventory_equip_ui=PASS`, `local_persistence_reload=PASS`, and `save_export_import=PASS`.

For screenshot evidence, set `ZHENQI_EVIDENCE_DIR` before the command. The 2026-08-18 review run wrote `00-initial-cjk-ui.png` through `15-inventory-equipped.png` under the ignored `.superpowers/.../task-12-evidence/fix-round-1` directory.

## Gameplay acceptance matrix

The 2026-08-18 run was automated and headless. It was not a human gameplay pass. `Automated PASS` identifies either Godot regression coverage or the explicit Playwright interaction evidence described below.

| Release check | Result | Evidence / remaining work |
| --- | --- | --- |
| Movement, jump, dodge | **Web automated PASS; human not run** | Playwright dispatched D/A/K/Space and captured distinct movement, airborne jump, and dodge frames. Feel and collision still need human browser play. |
| Basic attack and both Q/E/R bars | **Web automated partial PASS; human not run** | J and melee Q/E/R produced distinct frames; Shift visibly changed the HUD to ranged Q/E/R. Ranged Q/E/R inputs were dispatched at zero energy, so successful ranged casts still require an energy-backed playthrough. |
| Cooldowns survive form changes | **Automated PASS; manual not run** | `test_player_combat_state.gd` proves a melee cooldown remains active after switching away and back. |
| Energy gain from melee | **Automated PASS; manual not run** | State and hitbox tests prove confirmed melee hits restore energy and respect the cap. |
| Energy exhaustion/recovery | **Automated PASS; manual not run** | Insufficient energy rejects ranged casts; confirmed melee recovery is covered. Browser pacing still needs manual confirmation. |
| 15% common-drop boundary with debug seed | **Automated PASS; manual not run** | `test_loot_service.gd` proves `0.14` drops and `0.15` does not. |
| Boss material crafting | **Automated PASS; manual not run** | `test_progression_and_equipment.gd` verifies material requirements, deduction, and the crafted blade. |
| Set effects | **Automated PASS; manual not run** | Two-, three-, and five-piece thresholds plus rarity restrictions pass. |
| Death checkpoint | **Automated PASS; manual not run** | `test_level_director.gd` verifies the latest altar position and progression preservation. |
| Boss completion | **Automated PASS; manual not run** | Red Yan completion, material grant, and rolled equipment ownership pass. |
| Seal, altar, inventory equip UI | **Web automated PASS** | Playwright activated the gate seal and altar, imported an owned melee item, clicked Equip, and verified the exported equipped slot. |
| Reload save | **Web automated PASS** | Verified through the exported build and IndexedDB across a page reload. |
| Export/import save | **Web automated PASS** | Verified through the exported build, clipboard, JSON editor, and Import button. |

## Resolved and remaining release issues

- **Resolved:** the original Web build rendered Chinese as missing-glyph boxes. An OFL-licensed 126,452-byte Noto Sans CJK SC subset is now bundled and configured as Godot's global UI font; regenerated Web screenshots show readable Chinese.
- **Resolved:** browser verification previously treated only `requestfailed` events as asset failures. It now disables cache and fails on every non-2xx document or subresource response as well as network failures.
- Chromium logged two AudioContext warnings during startup because autoplay requires a user gesture. There were no console errors; audio playback after interaction still needs human confirmation.
- A complete start-to-Boss manual Chromium playthrough was not performed. Movement feel, skill feedback, encounter pacing, audio, the end-to-end crafting flow, and the epilogue remain awaiting human playtest.
- Godot's headless regression exits successfully but prints shutdown leak warnings. These should be investigated separately if clean shutdown output is a release requirement.

Release status: Web export, CJK UI rendering, core keyboard dispatch, seal/altar/equip UI, persistence, save transfer, and HTTP integrity are automated and verified. Full gameplay sign-off remains blocked by the unperformed human start-to-Boss pass and successful energy-backed ranged-skill/audio checks.
