#!/usr/bin/env python3
"""finish_web_build.py <folder>: makes an exported web build load fast.

The folder holds Godot's "Web" export plus phone.pck from the "Web Phone" preset. This puts tools/web_loader.js into
the page, shows the title picture (tools/title_page) while the game downloads, swaps the page icon for a small one, and stops the build if either download has grown past MAX_DOWNLOAD_MB.
"""
import hashlib, json, os, shutil, sys, zlib

TOOLS = os.path.dirname(os.path.abspath(__file__))
SPLASH = '<img id="status-splash" class="show-image--true fullsize--true use-filter--true" src="index.png" alt="">'
HIDE = "setStatusMode('hidden');"
START = "const engine = new Engine(GODOT_CONFIG);"
LOADER = """__CODE__
const GAME_FILES = __FILES__;
guardPointerLock(typeof Element !== 'undefined' ? Element.prototype : null);
configure(GODOT_CONFIG, pickPack(document.createElement('canvas').getContext('webgl2')), GAME_FILES);
window.fetch = keepingFetch(window.fetch.bind(window), window.caches, GAME_FILES);
"""


def main(folder: str) -> None:
    limit = float(os.environ.get("MAX_DOWNLOAD_MB", "60"))
    files, sent = {}, {}
    for name in ("index.pck", "phone.pck", "index.wasm"):
        with open(os.path.join(folder, name), "rb") as f:
            data = f.read()
        files[name] = {"size": len(data), "hash": hashlib.sha256(data).hexdigest()[:12]}
        sent[name] = len(zlib.compress(data, 6)) / 1e6  # the server sends files zipped
    for pack in ("index.pck", "phone.pck"):
        total = sent[pack] + sent["index.wasm"]
        print(f"{pack}: a first visit downloads {total:.1f} MB")
        if total > limit:
            sys.exit(f"{pack} makes the first visit {total:.1f} MB; the limit is {limit:g} MB")

    page_path = os.path.join(folder, "index.html")
    with open(page_path) as f:
        page = f.read()
    if any(page.count(part) != 1 for part in (START, SPLASH, HIDE, "</head>")):
        sys.exit("index.html does not start the engine the way this script expects")
    with open(os.path.join(TOOLS, "web_loader.js")) as f:
        code = f.read()
    loader = LOADER.replace("__CODE__", code).replace("__FILES__", json.dumps(files))
    page = page.replace(START, loader + START).replace(HIDE, f"whenReady(window, () => {HIDE[:-1]});")
    with open(os.path.join(TOOLS, "title_page/page.css")) as f:
        page = page.replace("</head>", f"<style>\n{f.read()}</style>\n\t</head>")
    with open(os.path.join(TOOLS, "title_page/page.html")) as f:
        page = page.replace(SPLASH, f.read().rstrip())
    with open(page_path, "w") as f:
        f.write(page)
    for name in ("title-wide.webp", "title-tall.webp", "title-name.webp"):
        shutil.copyfile(os.path.join(TOOLS, "title_page", name), os.path.join(folder, name))
    shutil.copyfile(os.path.join(TOOLS, "../assets/icons/web_icon.png"), os.path.join(folder, "index.icon.png"))


if __name__ == "__main__":
    main(sys.argv[1])
