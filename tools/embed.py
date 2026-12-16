#!/usr/bin/env python3
"""Inline the wasm module and the small JS helpers into one HTML file."""
import base64
import pathlib
import subprocess
import sys
from datetime import datetime
from zoneinfo import ZoneInfo

root = pathlib.Path(__file__).resolve().parents[1]
wasm_path, template_path, html_path, version_path = map(pathlib.Path, sys.argv[1:])

version = (root / "VERSION").read_text().strip()
sha = subprocess.check_output(["git", "rev-parse", "--short=7", "HEAD"], cwd=root, text=True).strip()
dirty = bool(subprocess.check_output(["git", "status", "--porcelain"], cwd=root, text=True).strip())
stamp = "v%s b%s %s%s" % (
    version,
    datetime.now(ZoneInfo("Europe/Berlin")).strftime("%Y%m%d-%H%M"),
    sha,
    "+" if dirty else "",
)

def inline(path):
    text = path.read_text()
    return "\n".join(line[7:] if line.startswith("export ") else line for line in text.splitlines())

wasm = base64.b64encode(wasm_path.read_bytes()).decode("ascii")
html = template_path.read_text()
html = html.replace("/*PMNE_JS*/", inline(root / "web" / "pmne.mjs"))
html = html.replace("/*STATE_JS*/", inline(root / "web" / "state.mjs"))
html = html.replace("/*BLOCKS_JS*/", inline(root / "web" / "blocks.mjs"))
html = html.replace("/*WASM_B64*/", wasm)
html = html.replace("/*STAMP*/", stamp)
if "/*WASM_B64*/" in html or "/*STAMP*/" in html:
    sys.exit("stamp or wasm token left in the page")
html_path.write_text(html)
version_path.write_text(stamp + "\n")
print(stamp)
