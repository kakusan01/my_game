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
- URL: `http://127.0.0.1:8766/index.html`, served by `python -m http.server`
- Launch and asset requests: **PASS** (HTTP 200, canvas initialized, no failed requests)
- Browser console errors and uncaught page errors: **PASS** (0)
- Local persistence: **PASS**. The test cleansed `gate_seal`, saved through the in-game Save button, confirmed the versioned JSON in IndexedDB `/userfs`, reloaded the page, and confirmed the saved state was restored.
- Save export/import: **PASS**. The test exported the saved snapshot, changed the live session, pasted/imported the exported JSON, and confirmed a second export exactly matched the original snapshot.

Repeat the browser check after exporting and starting the server documented in `docs/WEB_EXPORT.md`:

```powershell
$env:ZHENQI_WEB_URL = "http://127.0.0.1:8765/index.html"
python tests/test_web_release.py
```

Expected output includes `launch=PASS`, `console_errors=0`, `local_persistence_reload=PASS`, and `save_export_import=PASS`.

## Gameplay acceptance matrix

The 2026-08-18 run was automated and headless. It was not a full human gameplay pass. `Automated PASS` below means the behavior is covered by the Godot regression suite, not that it was manually played in Chromium.

| Release check | Result | Evidence / remaining work |
| --- | --- | --- |
| Movement, jump, dodge | **Manual not run** | Input actions and exact A/D/K/Space bindings pass `test_project_boot.gd`; feel, collision, and animation still need human browser play. |
| Both melee and ranged Q/E/R bars | **Manual not run** | Q/E/R bindings pass and the HUD ranged-form Q/E/R binding passes; both bars still need visual/manual confirmation. |
| Cooldowns survive form changes | **Automated PASS; manual not run** | `test_player_combat_state.gd` proves a melee cooldown remains active after switching away and back. |
| Energy gain from melee | **Automated PASS; manual not run** | State and hitbox tests prove confirmed melee hits restore energy and respect the cap. |
| Energy exhaustion/recovery | **Automated PASS; manual not run** | Insufficient energy rejects ranged casts; confirmed melee recovery is covered. Browser pacing still needs manual confirmation. |
| 15% common-drop boundary with debug seed | **Automated PASS; manual not run** | `test_loot_service.gd` proves `0.14` drops and `0.15` does not. |
| Boss material crafting | **Automated PASS; manual not run** | `test_progression_and_equipment.gd` verifies material requirements, deduction, and the crafted blade. |
| Set effects | **Automated PASS; manual not run** | Two-, three-, and five-piece thresholds plus rarity restrictions pass. |
| Death checkpoint | **Automated PASS; manual not run** | `test_level_director.gd` verifies the latest altar position and progression preservation. |
| Boss completion | **Automated PASS; manual not run** | Red Yan completion, material grant, and rolled equipment ownership pass. |
| Reload save | **Web automated PASS** | Verified through the exported build and IndexedDB across a page reload. |
| Export/import save | **Web automated PASS** | Verified through the exported build, clipboard, JSON editor, and Import button. |

## Observed issues and blocked sign-off

- The headless Web screenshot rendered Chinese UI text as missing-glyph boxes. No project CJK font is bundled. This is a visible release issue and blocks visual localization sign-off until a redistributable CJK font is added and the Web build is retested.
- Chromium logged two AudioContext warnings during startup because autoplay requires a user gesture. There were no console errors; audio playback after interaction still needs human confirmation.
- A complete start-to-Boss manual Chromium playthrough was not performed. Movement feel, skill feedback, encounter pacing, audio, the end-to-end crafting flow, and the epilogue remain awaiting human playtest.
- Godot's headless regression exits successfully but prints shutdown leak warnings. These should be investigated separately if clean shutdown output is a release requirement.

Release status: the Web artifact, persistence, and save transfer paths are verified, but full gameplay and visual release sign-off remain blocked by the unperformed manual pass and missing CJK glyph coverage.
