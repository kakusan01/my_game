"""Headless Chromium smoke test for an already-served build/web export."""

import json
import os

from playwright.sync_api import Page, sync_playwright


WEB_URL = os.environ.get("ZHENQI_WEB_URL", "http://127.0.0.1:8765/index.html")
BROWSER_CHANNEL = os.environ.get("ZHENQI_BROWSER_CHANNEL", "msedge")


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


with sync_playwright() as playwright:
    launch_options = {"headless": True}
    if BROWSER_CHANNEL:
        launch_options["channel"] = BROWSER_CHANNEL
    browser = playwright.chromium.launch(**launch_options)
    context = browser.new_context(viewport={"width": 1280, "height": 720})
    origin = WEB_URL.split("/index.html", maxsplit=1)[0]
    context.grant_permissions(["clipboard-read", "clipboard-write"], origin=origin)
    page = context.new_page()

    console_errors = []
    page_errors = []
    request_failures = []
    page.on(
        "console",
        lambda message: console_errors.append(message.text) if message.type == "error" else None,
    )
    page.on("pageerror", lambda error: page_errors.append(str(error)))
    page.on(
        "requestfailed",
        lambda request: request_failures.append(f"{request.url}: {request.failure}"),
    )

    response = page.goto(WEB_URL)
    if response is None or response.status != 200:
        raise AssertionError(f"Expected HTTP 200 for {WEB_URL}, got {response}.")
    wait_for_game(page)
    canvas = page.locator("#canvas")

    # Mutate the fresh session through the release UI, persist it, and inspect IDBFS.
    canvas.click(position={"x": 70, "y": 55})  # Cleanse gate seal.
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

    if console_errors or page_errors or request_failures:
        raise AssertionError(
            "Browser errors detected: "
            f"console={console_errors}, page={page_errors}, requests={request_failures}"
        )

    print(f"browser={browser.version}")
    print("launch=PASS")
    print("console_errors=0")
    print("local_persistence_reload=PASS")
    print("save_export_import=PASS")
    browser.close()
