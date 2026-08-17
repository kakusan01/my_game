# 《镇契：残月祠》Vertical Slice Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build and export a playable Godot 4 Web vertical slice of 《镇契：残月祠》, including the complete residual-moon level, dual-form combat, progression, loot, crafting, equipment, set effects, Boss, save data, and original blue-purple presentation.

**Architecture:** The game is a composition of Godot scenes backed by small, pure GDScript domain services. `PlayerCombatState`, `LootService`, `EquipmentService`, and `SaveService` are data-focused units covered by headless tests; player, enemies, UI, and level scenes consume these units through signals and a minimal `GameState` autoload. Content definitions are Resources so later chapters can add items, enemies, and abilities without editing combat code.

**Tech Stack:** Godot 4, GDScript, Godot Resource `.tres` data, Godot HTML5/Web export, browser `localStorage` through `user://`, native headless GDScript test runner.

**Spec:** `docs/superpowers/specs/2026-08-17-zhenqi-residual-moon-design.md`

## Global Constraints

- Target platform is a browser Web export; keyboard controls are `A/D`, `K`, `J`, `Space`, `Shift`, and `Q/E/R`.
- Use only original characters, names, art, sound, and story; never incorporate assets, names, or visual designs from existing games or TV properties.
- The visual base is deep indigo, moon-purple, and ghostfire cyan; red/orange is limited to brief danger, hit, seal, and enraged-Boss feedback.
- Gameplay code must keep melee and ranged Q/E/R ability sets independent. Switching form updates UI in the same frame and must not reset cooldowns or refund energy.
- Common enemies roll exactly a 15% white-equipment chance. Green-or-higher equipment comes only from Bosses; melee weapons come only from Boss-material crafting; ranged artifacts come only from Boss drops.
- Purple and orange items may activate five-piece sets at 2, 3, and 5 items. Any high-frequency energy, attack-speed, or invulnerability effect requires an explicit cooldown or rate limit.
- First-slice scope is one 15–20 minute level, level cap 10, three common enemy types, one elite, one Boss, one crafting altar, and the residual-moon set. Do not add multiplayer, monetization, touch controls, or later chapters.

---

## File Structure

| Path | Responsibility |
| --- | --- |
| `project.godot` | Godot application, display, rendering and input-map settings. |
| `autoload/game_state.gd` | Owns the active `GameSave`, emits inventory/progression change signals. |
| `domain/item_data.gd` | Typed immutable item definition Resource. |
| `domain/ability_data.gd` | Typed ability definition Resource for either form. |
| `domain/player_combat_state.gd` | Form, energy, cooldown and calculated-stat rules. |
| `domain/loot_service.gd` | Pure deterministic loot generation from an injected random source. |
| `domain/equipment_service.gd` | Equipment, set thresholds, stat aggregation and crafting validation. |
| `domain/game_save.gd` / `domain/save_service.gd` | Versioned serializable progress model and persistence. |
| `data/abilities/*.tres` | Six active ability definitions: three melee and three ranged. |
| `data/items/*.tres` / `data/recipes/*.tres` | Residual-moon items, ranged artifact, materials and first-tier blade recipe. |
| `actors/player/player.gd` / `actors/player/player.tscn` | Input, movement, animations and ability execution. |
| `actors/enemies/enemy.gd` / `actors/enemies/enemy.tscn` | Reusable hurtbox, AI state and death signal. |
| `actors/enemies/boss_red_yan.gd` / `actors/enemies/boss_red_yan.tscn` | Three-phase Boss behaviour and chapter-one loot source. |
| `systems/experience_service.gd` | Experience thresholds, level-up and three-choice seal progression. |
| `systems/combat_resolver.gd` | Damage, crit, control and interrupt outcomes. |
| `systems/level_director.gd` | Checkpoints, enemy encounters, two seals, exit and respawn flow. |
| `ui/hud.gd` / `ui/hud.tscn` | Same-frame form-specific Q/E/R skill bar, health, energy and boss status. |
| `ui/inventory_panel.gd` / `ui/altar_panel.gd` | Equip/set display and material-gated melee crafting. |
| `scenes/main_menu.tscn`, `scenes/residual_moon_shrine.tscn` | Play entry and assembled first level. |
| `assets/` | Original 24×24 pixel art, tiles, animations, particles, UI icons and OGG audio. |
| `tests/test_framework.gd` / `tests/test_*.gd` | Native headless tests, one test script per domain service. |
| `scripts/export_web.ps1` | Reproducible Web export command. |

## Task 1: Bootstrap a Testable Godot Project

**Files:**
- Create: `project.godot`
- Create: `autoload/game_state.gd`
- Create: `tests/test_framework.gd`
- Create: `tests/run_all_tests.gd`
- Create: `scripts/export_web.ps1`
- Test: `tests/test_framework.gd`

**Interfaces:**
- Produces: autoload `GameState`; test method `TestFramework.run(test_scripts: Array[String]) -> int`; Web-export script invoked as `powershell -ExecutionPolicy Bypass -File scripts/export_web.ps1`.

- [ ] **Step 1: Write the failing bootstrap test**

```gdscript
# tests/test_project_boot.gd
extends RefCounted

func run(t: TestFramework) -> void:
    t.assert_true(ProjectSettings.has_setting("application/config/name"), "project has a name")
    t.assert_true(InputMap.has_action("switch_form"), "form switch action exists")
```

- [ ] **Step 2: Run the headless test to verify it fails**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: FAIL because `project.godot` and the test runner do not yet exist.

- [ ] **Step 3: Create the project, input map and test runner**

Add named input actions for `move_left`, `move_right`, `jump`, `attack`, `dodge`, `switch_form`, `skill_q`, `skill_e`, and `skill_r`. Implement the shared assertion API:

```gdscript
class_name TestFramework
extends RefCounted
var failures: Array[String] = []

func assert_true(value: bool, message: String) -> void:
    if not value:
        failures.append(message)
```

`run_all_tests.gd` must instantiate `TestFramework`, load a fixed array of `test_*.gd` scripts, call `run(framework)` on each, print every failure, and call `OS.exit(1)` when `failures` is nonempty.

- [ ] **Step 4: Add a minimal safe global state**

```gdscript
extends Node
signal save_changed
var save: GameSave

func set_save(next_save: GameSave) -> void:
    save = next_save
    save_changed.emit()
```

- [ ] **Step 5: Run the test suite**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: PASS with zero failures.

- [ ] **Step 6: Commit**

```bash
git add project.godot autoload tests scripts/export_web.ps1
git commit -m "feat: bootstrap Godot Web project"
```

## Task 2: Define Typed Content and Progress Data

**Files:**
- Create: `domain/item_data.gd`
- Create: `domain/ability_data.gd`
- Create: `domain/game_save.gd`
- Create: `data/abilities/melee_*.tres`
- Create: `data/abilities/ranged_*.tres`
- Create: `data/items/*.tres`
- Test: `tests/test_content_data.gd`

**Interfaces:**
- Produces: `ItemData`, `AbilityData`, `GameSave`; every item has `id: StringName`, `slot: ItemData.Slot`, `rarity: ItemData.Rarity`, `set_id: StringName`, and `stats: Dictionary[StringName, float]`.
- Consumes: `TestFramework` from Task 1.

- [ ] **Step 1: Write failing content tests**

```gdscript
func run(t: TestFramework) -> void:
    var nail := AbilityData.new()
    nail.form = AbilityData.Form.RANGED
    nail.energy_cost = 3
    t.assert_equal(nail.energy_cost, 3, "ranged skill has an energy cost")
    t.assert_true(ItemData.Rarity.PURPLE > ItemData.Rarity.BLUE, "rarities are ordered")
```

- [ ] **Step 2: Verify the test fails**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: FAIL because `AbilityData` and `ItemData` are undefined.

- [ ] **Step 3: Add the Resource classes and initial data**

```gdscript
class_name AbilityData
extends Resource
enum Form { MELEE, RANGED }
@export var id: StringName
@export var form: Form
@export var cooldown_seconds := 0.0
@export var energy_cost := 0
@export var damage_multiplier := 1.0
@export var control_seconds := 0.0
```

Define Q/E/R melee resources as `回风斩` (dash slash), `镇势` (guard/counter), `断契式` (finisher); define Q/E/R ranged resources as `镇魂钉`, `缚灵符`, `雷火印`. Define five equipment slots and ordered white/green/blue/purple/orange rarities. `GameSave` must include `version`, level, experience, seals, material counts, owned item IDs and five equipped item IDs.

- [ ] **Step 4: Run content tests**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add domain data tests/test_content_data.gd tests/run_all_tests.gd
git commit -m "feat: add typed combat and item data"
```

## Task 3: Implement Dual-Form Combat State

**Files:**
- Create: `domain/player_combat_state.gd`
- Test: `tests/test_player_combat_state.gd`

**Interfaces:**
- Consumes: `AbilityData` from Task 2.
- Produces: `PlayerCombatState.switch_form() -> void`, `try_cast(ability: AbilityData, now_seconds: float) -> bool`, `on_melee_effective_hit(now_seconds: float) -> void`, signal `form_changed(form: AbilityData.Form)`.

- [ ] **Step 1: Write failing combat-state tests**

```gdscript
func run(t: TestFramework) -> void:
    var state := PlayerCombatState.new()
    state.energy = 5
    state.switch_form()
    t.assert_equal(state.form, AbilityData.Form.RANGED, "switch enters ranged form")
    var ranged_q := AbilityData.new()
    ranged_q.form = AbilityData.Form.RANGED
    ranged_q.energy_cost = 3
    t.assert_true(state.try_cast(ranged_q, 1.0), "sufficient energy casts ranged skill")
    t.assert_equal(state.energy, 2, "ranged cast spends energy")
    state.switch_form()
    state.on_melee_effective_hit(2.0)
    t.assert_equal(state.energy, 3, "melee hit restores one energy")
```

- [ ] **Step 2: Verify the test fails**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: FAIL because `PlayerCombatState` does not exist.

- [ ] **Step 3: Implement exact resource and cooldown rules**

```gdscript
class_name PlayerCombatState
extends RefCounted
signal form_changed(form: AbilityData.Form)
var form := AbilityData.Form.MELEE
var energy := 0
var energy_cap := 9
var cooldown_ends: Dictionary[StringName, float] = {}

func switch_form() -> void:
    form = AbilityData.Form.RANGED if form == AbilityData.Form.MELEE else AbilityData.Form.MELEE
    form_changed.emit(form)
```

`try_cast` must reject abilities from the inactive form, reject abilities still on cooldown, and reject ranged abilities without energy. It stores cooldown end times by ability ID; switching form never clears this dictionary. `on_melee_effective_hit` clamps energy to `energy_cap` after adding one point.

- [ ] **Step 4: Add regression cases and run tests**

Add tests proving form switching does not clear `cooldown_ends`, a ranged ability cannot cast with insufficient energy, and energy cannot exceed nine. Run the full suite.

- [ ] **Step 5: Commit**

```bash
git add domain/player_combat_state.gd tests/test_player_combat_state.gd tests/run_all_tests.gd
git commit -m "feat: add dual-form combat state"
```

## Task 4: Add Progression, Equipment, Sets and Crafting

**Files:**
- Create: `systems/experience_service.gd`
- Create: `domain/equipment_service.gd`
- Create: `data/recipes/residual_moon_blade.tres`
- Test: `tests/test_progression_and_equipment.gd`

**Interfaces:**
- Consumes: `GameSave`, `ItemData` from Task 2.
- Produces: `ExperienceService.grant(save: GameSave, amount: int) -> Array[StringName]`; `EquipmentService.calculate(items: Array[ItemData]) -> Dictionary[StringName, float]`; `EquipmentService.can_craft(recipe: RecipeData, materials: Dictionary[StringName, int]) -> bool`.

- [ ] **Step 1: Write failing progression and set tests**

```gdscript
func run(t: TestFramework) -> void:
    var service := EquipmentService.new()
    var effects := service.calculate(make_residual_moon_items(3))
    t.assert_equal(effects[&"potion_heal_speed"], 0.20, "two-piece sustain activates")
    t.assert_equal(effects[&"extra_energy_proc_chance"], 0.15, "three-piece energy effect activates")
    t.assert_true(service.can_craft(recipe, {&"red_yan_core": 2}), "boss material unlocks blade recipe")
```

- [ ] **Step 2: Verify the test fails**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: FAIL because equipment and recipe services do not exist.

- [ ] **Step 3: Implement progression and set aggregation**

Use level cap 10. `ExperienceService.grant` must return up to three offered seal IDs only at levels 3, 6, and 9. Implement exact `residual_moon` effects at 2/3/5 pieces; set counters must only count purple/orange items. Implement later-set definitions in data for `shadow_step`, `black_armor`, `thunder_break`, and `vermilion_hunt`, including their stated cooldown/rate limits, but do not put them into chapter-one loot.

- [ ] **Step 4: Implement crafting validation**

`RecipeData` identifies the output melee weapon and its required Boss materials. `can_craft` must reject any insufficient material map; a crafting method must deduct only after validation succeeds. No melee `ItemData` may be classified as a direct drop.

- [ ] **Step 5: Run tests**

Add tests for level cap, seal offer levels, 2/3/5 piece activation, white/blue set exclusion, crafting rejection and material deduction. Run the full suite and require PASS.

- [ ] **Step 6: Commit**

```bash
git add systems domain/equipment_service.gd data/recipes tests/test_progression_and_equipment.gd tests/run_all_tests.gd
git commit -m "feat: add progression equipment sets and crafting"
```

## Task 5: Implement Restricted Loot Rules

**Files:**
- Create: `domain/loot_service.gd`
- Create: `domain/random_source.gd`
- Test: `tests/test_loot_service.gd`

**Interfaces:**
- Consumes: `ItemData`, all item Resources, `RandomSource`.
- Produces: `LootService.roll_common(rng: RandomSource) -> Array[ItemData]`; `LootService.roll_boss(boss_id: StringName, chapter: int, rng: RandomSource) -> Dictionary` with `materials` and `items` keys.

- [ ] **Step 1: Write failing deterministic loot tests**

```gdscript
func run(t: TestFramework) -> void:
    var rng := FixedRandomSource.new([0.14, 0.0])
    var loot := LootService.new(catalog).roll_common(rng)
    t.assert_equal(loot.size(), 1, "0.14 receives the 15 percent common white drop")
    t.assert_equal(loot[0].rarity, ItemData.Rarity.WHITE, "common drop is white")
    var boss := LootService.new(catalog).roll_boss(&"red_yan", 1, FixedRandomSource.new([0.0, 0.99]))
    t.assert_true(boss.materials.has(&"red_yan_core"), "boss always yields its material")
    t.assert_false(has_melee_weapon(boss.items), "boss never directly drops a melee weapon")
```

- [ ] **Step 2: Verify failure**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: FAIL because the loot service is absent.

- [ ] **Step 3: Implement injectable random source and exact first-chapter table**

`RandomSource.next_float() -> float` wraps `RandomNumberGenerator`; `FixedRandomSource` returns a supplied sequence for tests. `roll_common` adds one white non-weapon item when `next_float() < 0.15`, otherwise none. `roll_boss` always adds `red_yan_core`; it may add only green, blue or purple chapter-one armor/bell/boots and the ranged `赤魇灯匣`. It must never return white items, orange items, future sets, or melee weapons. Later chapters select their own higher-quality weighted table from data.

- [ ] **Step 4: Add boundary and pool tests**

Test `0.15` gives no common item, every common result is white, every Boss material is present, all Boss equipment is green-or-higher, and chapter-one cannot roll orange or a melee slot. Run the full suite.

- [ ] **Step 5: Commit**

```bash
git add domain/loot_service.gd domain/random_source.gd tests/test_loot_service.gd tests/run_all_tests.gd
git commit -m "feat: enforce chapter one loot rules"
```

## Task 6: Build the Player Scene and Form-Swapping Skill Bar

**Files:**
- Create: `actors/player/player.tscn`
- Create: `actors/player/player.gd`
- Create: `ui/hud.tscn`
- Create: `ui/hud.gd`
- Test: `tests/test_hud_form_binding.gd`

**Interfaces:**
- Consumes: `PlayerCombatState`, six `AbilityData` Resources, calculated equipment stats.
- Produces: `Player.form_switched(form: AbilityData.Form)`, `Hud.bind_combat_state(state: PlayerCombatState) -> void`, `Hud.set_abilities(abilities: Array[AbilityData]) -> void`.

- [ ] **Step 1: Write a failing HUD binding test**

```gdscript
func run(t: TestFramework) -> void:
    var hud := Hud.new()
    var state := PlayerCombatState.new()
    hud.bind_combat_state(state)
    state.switch_form()
    t.assert_equal(hud.current_form, AbilityData.Form.RANGED, "HUD switches with combat form")
    t.assert_equal(hud.visible_ability_ids, PackedStringArray(["soul_nail", "bind_spirit", "thunder_fire"]), "HUD exposes ranged QER")
```

- [ ] **Step 2: Verify failure**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: FAIL because `Hud` is absent.

- [ ] **Step 3: Implement movement, attacks, dodge and skill calls**

Use `CharacterBody2D` and move left/right with `A/D`; bind `K` to a jump that is only legal while grounded; bind `Space` to an invulnerable dodge window. `J` selects the form-appropriate basic attack animation. Player code asks `PlayerCombatState.try_cast()` before it creates each Q/E/R hitbox/projectile. Effective melee hitboxes call `on_melee_effective_hit()` exactly once per target per swing.

- [ ] **Step 4: Implement same-frame HUD replacement**

Subscribe to `form_changed`; in the signal handler set the three icons, names, cooldown labels, and disabled state from the relevant three-item list before the next process frame. Show a 9-segment energy bar only as the ranged resource and preserve cooldown overlays when form changes.

- [ ] **Step 5: Run automated and manual checks**

Run the full headless suite. Start the editor scene and manually verify A/D, K, J, Space, Shift and Q/E/R; confirm a melee cooldown remains visible after switching away and back.

- [ ] **Step 6: Commit**

```bash
git add actors/player ui/hud.tscn ui/hud.gd tests/test_hud_form_binding.gd tests/run_all_tests.gd
git commit -m "feat: add player movement and dual-form HUD"
```

## Task 7: Add Damage, Enemies and Boss Phases

**Files:**
- Create: `systems/combat_resolver.gd`
- Create: `actors/enemies/enemy.tscn`
- Create: `actors/enemies/enemy.gd`
- Create: `actors/enemies/boss_red_yan.tscn`
- Create: `actors/enemies/boss_red_yan.gd`
- Test: `tests/test_combat_resolver.gd`

**Interfaces:**
- Consumes: `PlayerCombatState`, calculated equipment stats, `LootService`.
- Produces: `CombatResolver.resolve(hit: HitData, defender: CombatantData, now_seconds: float) -> DamageResult`; `Enemy.died(enemy_id: StringName, is_boss: bool)`; `BossRedYan.phase_changed(phase: int)`.

- [ ] **Step 1: Write failing damage and control tests**

```gdscript
func run(t: TestFramework) -> void:
    var outcome := CombatResolver.resolve(hit, defender, 1.0)
    t.assert_true(outcome.damage > 0, "successful hit deals damage")
    t.assert_equal(outcome.control_seconds, 1.5, "control duration is retained")
    t.assert_true(outcome.interrupted, "interruptible cast is interrupted")
```

- [ ] **Step 2: Verify failure**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: FAIL because combat classes are undefined.

- [ ] **Step 3: Implement reusable enemy contract**

`Enemy` owns health, a `Hurtbox`, a small AI state machine and a death signal. Implement three scenes from it: `wandering_soul` chases, `paper_puppet` telegraphs a heavy melee strike, and `lamp_wisp` fires a slow projectile; derive `rift_contract_attendant` as the elite with a shield window. Each emits the same death signal used by the level director.

- [ ] **Step 4: Implement Red Yan’s three phase table**

At 100–67% health, use melee pressure and `回风斩`-like dash attacks. At 67–34%, summon ghostfire and cast distorted `镇魂钉`/`缚灵符`. At 34–0%, alternate both sets rapidly and show a purple-black contract-rift telegraph before dangerous actions. Phase transitions are invulnerable for at most 0.8 seconds and never reset player progress.

- [ ] **Step 5: Run tests and play the combat encounter**

Run the headless suite. In-editor, check that blue-purple telegraphs are distinguishable, `镇势` can counter an interruptible action, `缚灵符` controls a valid enemy, and the Boss enters all three phases.

- [ ] **Step 6: Commit**

```bash
git add systems/combat_resolver.gd actors/enemies tests/test_combat_resolver.gd tests/run_all_tests.gd
git commit -m "feat: add enemies combat and Red Yan boss"
```

## Task 8: Assemble Residual Moon Shrine and Checkpoints

**Files:**
- Create: `scenes/residual_moon_shrine.tscn`
- Create: `systems/level_director.gd`
- Create: `scenes/checkpoint_shrine.tscn`
- Test: `tests/test_level_director.gd`

**Interfaces:**
- Consumes: `Enemy.died`, `GameState`, `ExperienceService`, `LootService`.
- Produces: `LevelDirector.seal_cleansed(seal_id: StringName)`, `LevelDirector.respawn_requested(position: Vector2)`, `LevelDirector.chapter_completed()`.

- [ ] **Step 1: Write failing level-state tests**

```gdscript
func run(t: TestFramework) -> void:
    var director := LevelDirector.new()
    director.cleanse_seal(&"gate_seal")
    t.assert_true(director.is_seal_cleansed(&"gate_seal"), "cleaned seal persists")
    director.set_checkpoint(&"corridor_altar")
    t.assert_equal(director.respawn_checkpoint_id(), &"corridor_altar", "death returns to latest altar")
```

- [ ] **Step 2: Verify failure**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: FAIL because `LevelDirector` is absent.

- [ ] **Step 3: Create the three level regions**

Build parallax backgrounds and collision tiles for 祠门夜道, 断碑回廊, and 残月正殿. Place teaching prompts in region one, the elite and first usable altar in region two, two cleanse interactions across the first two regions, and a Boss gate in region three. Connect enemy death signals to experience and loot services.

- [ ] **Step 4: Implement death and completion flow**

On player death, respawn at the latest activated altar; do not remove saved equipment, materials, experience, or cleansed seals. Common enemy instances respawn; cleansed seals do not. Defeating Red Yan signals chapter completion, grants its material loot, reveals the `赤魇灯匣` result if rolled, and opens the epilogue panel.

- [ ] **Step 5: Run tests and a full level walk**

Run the suite. Manually traverse all three regions, cleanse both seals, die after activating the corridor altar, defeat the Boss, and verify completion state.

- [ ] **Step 6: Commit**

```bash
git add scenes/residual_moon_shrine.tscn scenes/checkpoint_shrine.tscn systems/level_director.gd tests/test_level_director.gd tests/run_all_tests.gd
git commit -m "feat: add residual moon shrine level"
```

## Task 9: Implement Inventory, Altar and Player-Facing Growth UI

**Files:**
- Create: `ui/inventory_panel.tscn`
- Create: `ui/inventory_panel.gd`
- Create: `ui/altar_panel.tscn`
- Create: `ui/altar_panel.gd`
- Create: `ui/level_up_panel.tscn`
- Create: `ui/level_up_panel.gd`
- Test: `tests/test_inventory_ui_binding.gd`

**Interfaces:**
- Consumes: `GameState.save`, `EquipmentService`, `RecipeData`, `ExperienceService`.
- Produces: `InventoryPanel.refresh(save: GameSave) -> void`, `AltarPanel.craft_requested(recipe_id: StringName)`, `LevelUpPanel.seal_selected(seal_id: StringName)`.

- [ ] **Step 1: Write failing UI data-binding test**

```gdscript
func run(t: TestFramework) -> void:
    var panel := InventoryPanel.new()
    panel.refresh(save_with_three_residual_items())
    t.assert_true(panel.set_effect_text.contains("15%"), "active three-piece bonus is shown")
```

- [ ] **Step 2: Verify failure**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: FAIL because inventory UI is absent.

- [ ] **Step 3: Implement inventory and equip refresh**

Show five equipment slots, item rarity border, direct stat lines, active set thresholds, owned materials and current level. Calls to equip must validate the slot, update `GameState.save`, calculate stats through `EquipmentService`, then refresh the HUD and inventory signal subscribers.

- [ ] **Step 4: Implement altar and level-up panels**

The altar must show `赤魇灯匣` material requirement and disable craft while materials are insufficient; successful craft subtracts material and adds the specified melee blade. At levels 3, 6 and 9, present exactly three valid seal choices returned by `ExperienceService`; a chosen seal cannot reappear.

- [ ] **Step 5: Run tests and manual UI checks**

Run all tests. In game, equip/unequip three matching purple items, confirm the 2- and 3-piece set text and calculated stats update immediately, reject insufficient crafting, then craft after obtaining materials.

- [ ] **Step 6: Commit**

```bash
git add ui tests/test_inventory_ui_binding.gd tests/run_all_tests.gd
git commit -m "feat: add inventory altar and progression UI"
```

## Task 10: Add Versioned Browser Save and Backup Operations

**Files:**
- Create: `domain/save_service.gd`
- Create: `ui/save_panel.tscn`
- Create: `ui/save_panel.gd`
- Test: `tests/test_save_service.gd`

**Interfaces:**
- Consumes: `GameSave` from Task 2 and `GameState` from Task 1.
- Produces: `SaveService.save_game(save: GameSave) -> Error`, `SaveService.load_game() -> GameSave`, `SaveService.export_json(save: GameSave) -> String`, `SaveService.import_json(text: String) -> GameSave`.

- [ ] **Step 1: Write failing serialization tests**

```gdscript
func run(t: TestFramework) -> void:
    var encoded := SaveService.export_json(save_with_equipment())
    var restored := SaveService.import_json(encoded)
    t.assert_equal(restored.level, 6, "level round-trips")
    t.assert_equal(restored.equipped[&"weapon"], &"residual_blade", "equipment round-trips")
    t.assert_equal(SaveService.import_json("not json").version, GameSave.CURRENT_VERSION, "bad save uses safe default")
```

- [ ] **Step 2: Verify failure**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: FAIL because `SaveService` is absent.

- [ ] **Step 3: Implement safe persistence and migration**

Persist JSON to `user://zhenqi_save.json`. `GameSave.CURRENT_VERSION` is an integer constant; missing known fields receive defaults, unknown fields are ignored, malformed JSON yields a fresh level-one save and records a warning. The save panel copies export JSON to the clipboard where supported and accepts pasted import text after validation.

- [ ] **Step 4: Run tests and browser persistence check**

Run the suite. Run a local Web export, change equipment and level, reload the page, verify the state remains; export, clear browser site data, import, and verify the same state returns.

- [ ] **Step 5: Commit**

```bash
git add domain/save_service.gd ui/save_panel.tscn ui/save_panel.gd tests/test_save_service.gd tests/run_all_tests.gd
git commit -m "feat: add browser save import and export"
```

## Task 11: Produce Original Pixel Art, Effects and Audio

**Files:**
- Create: `assets/sprites/player/*.png`
- Create: `assets/sprites/enemies/*.png`
- Create: `assets/tiles/residual_moon_tileset.png`
- Create: `assets/ui/*.png`
- Create: `assets/audio/music/*.ogg`
- Create: `assets/audio/sfx/*.ogg`
- Modify: `actors/player/player.tscn`, enemy scenes, `scenes/residual_moon_shrine.tscn`, `ui/hud.tscn`

**Interfaces:**
- Consumes: named entities and attacks from Tasks 2, 6, 7, and 8.
- Produces: all scene sprites, frame animations, tiles, HUD icons, sound effects and two looping music tracks needed by the vertical slice.

- [ ] **Step 1: Create the visual asset manifest before drawing**

Create `assets/ASSET_MANIFEST.md` listing exact assets: a 24×24 player idle/run/jump/dodge sheet; melee and ranged attack sheets; three common enemies, elite and three Boss phases; shrine tiles; deep-indigo/moon-purple UI plates; six skill icons; purple/cyan particles; one exploration loop, one Boss loop, and sound effects for hit, recovery, cast, control, dodge, Boss warning and seal.

- [ ] **Step 2: Produce original low-resolution art to the defined palette**

Create all manifest art in the specified deep-indigo, moon-purple and ghostfire-cyan palette. Use red/orange only for damage/enraged/seal frames. Keep player and enemies readable at 24×24: the player silhouette needs short cape, tied hair and back-mounted soul casket; no helmeted or borrowed visual motifs.

- [ ] **Step 3: Assign animations and feedback assets**

Configure `AnimatedSprite2D` or `AnimationPlayer` for movement, three-hit melee, each form’s three abilities, dodge, hit and death. Attach distinct visual feedback: purple-silver arcs for melee, blue-purple seals for ranged, cyan ring for control, and purple-black ground glyphs for Boss warnings.

- [ ] **Step 4: Add audio routing and music phase changes**

Use named audio buses `Music`, `Sfx`, and `Ui`. Exploration uses cold xun/synth/erhu texture; Boss phase two crossfades to the combat loop and phase three layers distorted drum/human texture. Trigger distinct SFX for effective melee energy recovery, remote energy spending, control confirmation and danger warning.

- [ ] **Step 5: Visual and audio acceptance pass**

At 1280×720 and 1920×1080, play the full level and verify all attacks are distinguishable without relying on text, HUD remains readable, no asset uses prohibited intellectual property, music changes at the Boss phase boundary, and volume sliders affect the correct buses.

- [ ] **Step 6: Commit**

```bash
git add assets actors scenes ui
git commit -m "feat: add original residual moon presentation"
```

## Task 12: Web Export, Full Verification and Release Handoff

**Files:**
- Modify: `scripts/export_web.ps1`
- Create: `docs/PLAYTEST.md`
- Create: `docs/WEB_EXPORT.md`
- Create: `build/web/` (generated, ignored except a release artifact outside source control)

**Interfaces:**
- Consumes: the complete playable project.
- Produces: browser-ready `index.html`, playable local test URL, documented controls and a repeatable verification record.

- [ ] **Step 1: Write the final regression invocation in documentation**

Add `docs/PLAYTEST.md` with this required automated command and expected result:

```text
godot --headless --path . --script res://tests/run_all_tests.gd
Expected: exit code 0 and “0 failures”.
```

- [ ] **Step 2: Run all automated tests**

Run: `godot --headless --path . --script res://tests/run_all_tests.gd`

Expected: PASS. Fix every failure before continuing; do not weaken a test to hide a defect.

- [ ] **Step 3: Export the Web build**

Implement `scripts/export_web.ps1` to verify a configured Godot executable, remove only the explicit `build/web` output directory after confirming it is inside the repository, then run:

```powershell
& $GodotPath --headless --path $PSScriptRoot/.. --export-release "Web" "$PSScriptRoot/../build/web/index.html"
```

Document how to serve `build/web` using a local static server; do not open files directly because browsers restrict Web asset loading.

- [ ] **Step 4: Perform release playtest**

In Chromium, start a new save and complete: movement/jump/dodge; both Q/E/R skill bars; cooldown persistence across form changes; energy gain from melee; energy exhaustion/recovery; a 15% common-drop boundary test using the debug seed; Boss material crafting; set effects; death checkpoint; Boss completion; reload save; export/import save.

- [ ] **Step 5: Record results and commit source changes**

Add actual pass/fail results, browser version, date and any fixed issue to `docs/PLAYTEST.md`. Do not commit generated `build/web` unless explicitly requested.

```bash
git add scripts/export_web.ps1 docs/PLAYTEST.md docs/WEB_EXPORT.md .gitignore
git commit -m "docs: verify Web vertical slice release"
```

## Plan Self-Review

### Spec coverage

- Browser/Godot target, controls, and original IP constraints: Tasks 1, 6, 11, 12.
- Dual form and independent skill/cooldown/energy rules: Tasks 2, 3, 6.
- Level, enemies, two seals, Boss, checkpoint and story result: Tasks 7 and 8.
- Level-up seals, equipment slots/rarities, restricted drop sources, materials, crafting, and diverse sets: Tasks 2, 4, 5, 9.
- Blue-purple art direction, readable combat effects and BGM: Task 11.
- Data boundaries, errors, versioned browser saves, tests and Web verification: Tasks 1, 2, 3, 4, 5, 9, 10, 12.

### Placeholder scan

The plan contains no unassigned implementation placeholders. Asset creation is bounded by the explicit manifest in Task 11; every test task has concrete assertions, commands, and expected outcomes.

### Type consistency

`ItemData`, `AbilityData`, `GameSave`, `PlayerCombatState`, `EquipmentService`, `LootService`, `ExperienceService`, `LevelDirector`, and `SaveService` are introduced before their consuming tasks. All later tasks use the method names and data fields declared by earlier tasks.
