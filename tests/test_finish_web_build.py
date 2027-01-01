"""python3 -m unittest tests/test_finish_web_build.py: the exported page gets the loader, and a heavy download stops the build."""
import os, subprocess, sys, tempfile, unittest
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPLASH = '<img id="status-splash" class="show-image--true fullsize--true use-filter--true" src="index.png" alt="">'
HIDE = "setStatusMode('hidden');"
PAGE = '<head></head>' + SPLASH + '<script src="index.js"></script><script>\nconst GODOT_CONFIG = {"fileSizes":{"index.pck":3,"index.wasm":4}};\nconst engine = new Engine(GODOT_CONFIG);\nengine.startGame({}).then(() => {' + HIDE + '}, f);\n</script>'

class FinishWebBuild(unittest.TestCase):
    def build(self, page=PAGE, phone=b"phone", env=None):
        d = tempfile.mkdtemp()
        for name, data in {"index.html": page.encode(), "index.pck": b"pck", "phone.pck": phone, "index.wasm": b"wasm", "index.icon.png": b"big"}.items():
            with open(os.path.join(d, name), "wb") as f: f.write(data)
        r = subprocess.run([sys.executable, os.path.join(ROOT, "tools/finish_web_build.py"), d], capture_output=True, text=True, env={**os.environ, **(env or {})})
        with open(os.path.join(d, "index.html")) as f: return r, f.read(), d

    def test_page_starts_the_engine_through_the_loader(self):
        r, page, d = self.build()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn('"phone.pck": {"size": 5, "hash": "', page)
        self.assertLess(page.index("function pickPack"), page.index("new Engine(GODOT_CONFIG)"))
        self.assertLess(page.index("guardPointerLock(typeof Element !== 'undefined' ? Element.prototype : null);"), page.index("new Engine(GODOT_CONFIG)"))
        self.assertEqual(page.count("new Engine("), 1)
        self.assertNotIn("__FILES__", page)

    def test_title_picture_shows_before_the_game(self):
        _, page, d = self.build()
        self.assertNotIn(SPLASH, page)
        self.assertLess(page.index('src="title-name.webp"'), page.index('src="index.js"'))
        sent = 0
        for name in ("title-wide.webp", "title-tall.webp", "title-name.webp"):
            self.assertIn(name, page)
            sent += os.path.getsize(os.path.join(d, name))
        self.assertLess(sent, 500_000)

    def test_title_picture_stays_until_the_game_is_ready(self):
        _, page, _ = self.build()
        self.assertIn("whenReady(window, () => " + HIDE[:-1] + ");", page)
        self.assertEqual(page.count(HIDE[:-1]), 1)

    def test_small_icon(self):
        _, _, d = self.build()
        self.assertLess(os.path.getsize(os.path.join(d, "index.icon.png")), 150_000)
        with open(os.path.join(d, "index.icon.png"), "rb") as f: self.assertEqual(f.read(4), b"\x89PNG")

    def test_unknown_page_stops_the_build(self):
        r, _, _ = self.build(page="<html></html>")
        self.assertNotEqual(r.returncode, 0)

    def test_heavy_download_stops_the_build(self):
        r, _, _ = self.build(phone=os.urandom(2_000_000), env={"MAX_DOWNLOAD_MB": "1"})
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("phone.pck", r.stderr)

if __name__ == "__main__": unittest.main()
