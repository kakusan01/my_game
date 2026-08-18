"""Headless Chromium smoke test for an already-served build/web export."""

import json
import os
from hashlib import sha256
from pathlib import Path

from playwright.sync_api import Page, sync_playwright


WEB_URL = os.environ.get("ZHENQI_WEB_URL", "http://127.0.0.1:8765/index.html")
BROWSER_CHANNEL = os.environ.get("ZHENQI_BROWSER_CHANNEL", "msedge")
EVIDENCE_DIR = os.environ.get("ZHENQI_EVIDENCE_DIR", "")


def wait_for_game(page: Page) -> None:
    page.wait_for_load_state("networkidle")
    page.locator("#canvas").wait_for(state="visible")
    page.wait_for_function("document.querySelector('#status') === null")
    page.wait_for_timeout(1500)


def read_persisted_save(page: Page) -> dict:
    text = page.evaluate(
        """async () => {
            const database = await new Promise((resolve, reject) => {
                const request = indexedDB.open('/userfs');
                request.onsuccess = () => resolve(request.result);
                request.onerror = () => reject(request.error);
            });
            try {
                const transaction = database.transaction('FILE_DATA', 'readonly');
                const store = transaction.objectStore('FILE_DATA');
                const keys = await new Promise((resolve, reject) => {
                    const request = store.getAllKeys();
                    request.onsuccess = () => resolve(request.result);
                    request.onerror = () => reject(request.error);
                });
                for (const key of keys) {
                    if (!String(key).endsWith('/zhenqi_save.json')) continue;
                    const value = await new Promise((resolve, reject) => {
                        const request = store.get(key);
                        request.onsuccess = () => resolve(request.result);
                        request.onerror = () => reject(request.error);
                    });
                    return new TextDecoder().decode(value.contents);
                }
                return null;
            } finally {
                database.close();
            }
        }"""
    )
    if text is None:
        raise AssertionError("Web save was not persisted to IndexedDB /userfs.")
    return json.loads(text)


def capture_frame(page: Page, label: str, hashes: list[str]) -> None:
    image = page.screenshot()
    hashes.append(sha256(image).hexdigest())
    if EVIDENCE_DIR:
        directory = Path(EVIDENCE_DIR)
        directory.mkdir(parents=True, exist_ok=True)
        (directory / f"{label}.png").write_bytes(image)


def exercise_gameplay_inputs(page: Page, canvas, hashes: list[str]) -> list[str]:
    actions = []
    canvas.click(position={"x": 600, "y": 340})
    capture_frame(page, "00-initial-cjk-ui", hashes)

    for key, hold_ms, label in [
        ("d", 350, "01-move-right-d"),
        ("a", 250, "02-move-left-a"),
    ]:
        page.keyboard.down(key)
        page.wait_for_timeout(hold_ms)
        page.keyboard.up(key)
        page.wait_for_timeout(80)
        capture_frame(page, label, hashes)
        actions.append(key.upper())

    for key, wait_ms, label in [
        ("k", 100, "03-jump-k"),
        ("j", 80, "04-basic-attack-j"),
        ("Space", 80, "05-dodge-space"),
        ("q", 80, "06-melee-q"),
        ("e", 80, "07-melee-e"),
        ("r", 80, "08-melee-r"),
        ("Shift", 120, "09-switch-ranged-shift"),
        ("q", 80, "10-ranged-q-input"),
        ("e", 80, "11-ranged-e-input"),
        ("r", 80, "12-ranged-r-input"),
    ]:
        page.keyboard.press(key)
        page.wait_for_timeout(wait_ms)
        capture_frame(page, label, hashes)
        actions.append(key.upper())

    if len(set(hashes)) < 6:
        raise AssertionError("Gameplay input sequence did not produce enough distinct rendered frames.")
    return actions


with sync_playwright() as playwright:
    launch_options = {"headless": True}
    if BROWSER_CHANNEL:
        launch_options["channel"] = BROWSER_CHANNEL
    browser = playwright.chromium.launch(**launch_options)
    context = browser.new_context(viewport={"width": 1280, "height": 720})
    origin = WEB_URL.split("/index.html", maxsplit=1)[0]
    context.grant_permissions(["clipboard-read", "clipboard-write"], origin=origin)
    page = context.new_page()
    devtools = context.new_cdp_session(page)
    devtools.send("Network.enable")
    devtools.send("Network.setCacheDisabled", {"cacheDisabled": True})

    console_errors = []
    page_errors = []
    request_failures = []
    http_response_errors = []
    page.on(
        "console",
        lambda message: console_errors.append(message.text) if message.type == "error" else None,
    )
    page.on("pageerror", lambda error: page_errors.append(str(error)))
    page.on(
        "requestfailed",
        lambda request: request_failures.append(f"{request.url}: {request.failure}"),
    )
    page.on(
        "response",
        lambda item: http_response_errors.append(f"{item.status} {item.url}")
        if item.status < 200 or item.status >= 300
        else None,
    )

    response = page.goto(WEB_URL)
    if response is None or response.status != 200:
        raise AssertionError(f"Expected HTTP 200 for {WEB_URL}, got {response}.")
    wait_for_game(page)
    canvas = page.locator("#canvas")
    frame_hashes = []
    gameplay_actions = exercise_gameplay_inputs(page, canvas, frame_hashes)

    # Reset the unsaved gameplay session before deterministic save/UI checks.
    page.reload()
    wait_for_game(page)
    canvas = page.locator("#canvas")

    # Mutate the fresh session through the release UI, persist it, and inspect IDBFS.
    canvas.click(position={"x": 70, "y": 55})  # Cleanse gate seal.
    canvas.click(position={"x": 160, "y": 55})  # Activate corridor altar.
    capture_frame(page, "13-seal-and-altar-ui", frame_hashes)
    canvas.click(position={"x": 905, "y": 415})  # Save.
    page.wait_for_timeout(1000)
    persisted = read_persisted_save(page)
    if persisted.get("version") != 1 or persisted.get("seals") != ["gate_seal"]:
        raise AssertionError(f"Unexpected persisted save: {persisted}")

    # Export, mutate the session, then import the exported snapshot back through the UI.
    canvas.click(position={"x": 1010, "y": 415})  # Export JSON.
    page.wait_for_timeout(250)
    exported_text = page.evaluate("navigator.clipboard.readText()")
    exported = json.loads(exported_text)
    if exported != persisted:
        raise AssertionError("Exported JSON does not match the persisted save.")

    canvas.click(position={"x": 250, "y": 55})  # Cleanse moon seal after export.
    page.evaluate("text => navigator.clipboard.writeText(text)", exported_text)
    canvas.click(position={"x": 1050, "y": 500})  # JSON editor.
    page.keyboard.press("Control+A")
    page.keyboard.press("Control+V")
    page.wait_for_timeout(250)
    canvas.click(position={"x": 1060, "y": 590})  # Import pasted JSON.
    page.wait_for_timeout(250)
    canvas.click(position={"x": 1010, "y": 415})  # Export imported state again.
    page.wait_for_timeout(250)
    imported = json.loads(page.evaluate("navigator.clipboard.readText()"))
    if imported != exported:
        raise AssertionError(f"Save import did not restore the exported snapshot: {imported}")

    # A page reload must restore the previously saved snapshot from IndexedDB.
    page.reload()
    wait_for_game(page)
    page.locator("#canvas").click(position={"x": 1010, "y": 415})
    page.wait_for_timeout(250)
    reloaded = json.loads(page.evaluate("navigator.clipboard.readText()"))
    if reloaded != persisted:
        raise AssertionError(f"Reload did not restore the persisted save: {reloaded}")

    # Import an owned melee item, then equip it through the visible first inventory row.
    equipment_seed = {
        "equipped": {
            "armor": "",
            "bell": "",
            "boots": "",
            "melee_weapon": "",
            "ranged_artifact": "",
        },
        "experience": 0,
        "level": 1,
        "materials": {},
        "offered_seals": [],
        "owned_item_ids": ["residual_blade"],
        "pending_seal_offers": [],
        "seals": ["gate_seal"],
        "version": 1,
    }
    equipment_text = json.dumps(equipment_seed, separators=(",", ":"))
    page.locator("#canvas").click(position={"x": 1050, "y": 500})
    page.keyboard.press("Control+A")
    page.keyboard.type(equipment_text, delay=1)
    page.locator("#canvas").click(position={"x": 1060, "y": 590})
    page.wait_for_timeout(300)
    capture_frame(page, "14-inventory-equip-available", frame_hashes)
    page.locator("#canvas").click(position={"x": 960, "y": 292})
    page.wait_for_timeout(300)
    capture_frame(page, "15-inventory-equipped", frame_hashes)
    page.locator("#canvas").click(position={"x": 1010, "y": 415})
    page.wait_for_timeout(250)
    equipped = json.loads(page.evaluate("navigator.clipboard.readText()"))
    if equipped["equipped"]["melee_weapon"] != "residual_blade":
        raise AssertionError(f"Inventory equip click did not equip the owned melee item: {equipped}")

    if console_errors or page_errors or request_failures or http_response_errors:
        raise AssertionError(
            "Browser errors detected: "
            f"console={console_errors}, page={page_errors}, requests={request_failures}, "
            f"http={http_response_errors}"
        )

    print(f"browser={browser.version}")
    print("launch=PASS")
    print("console_errors=0")
    print("non_2xx_http_responses=0")
    print(f"gameplay_inputs={','.join(gameplay_actions)}")
    print(f"distinct_gameplay_frames={len(set(frame_hashes))}")
    print("seal_altar_ui=PASS")
    print("inventory_equip_ui=PASS")
    print("local_persistence_reload=PASS")
    print("save_export_import=PASS")
    browser.close()
