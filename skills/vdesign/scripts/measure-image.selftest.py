#!/usr/bin/env python3
"""Self-check for measure-image.py. Prints PASS, FAIL or SKIP (no Pillow)."""
import json
import os
import subprocess
import sys
import tempfile

try:
    from PIL import Image
except ImportError:
    print("SKIP measure-image self-test: Pillow is not installed")
    sys.exit(0)

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "measure-image.py")


def run(*args):
    return subprocess.run([sys.executable, SCRIPT, *args], capture_output=True, text=True)


with tempfile.TemporaryDirectory() as tmp:
    warm, cool, board = (os.path.join(tmp, n) for n in ("warm.png", "cool.png", "board.png"))
    Image.new("RGB", (40, 30), (220, 120, 40)).save(warm)
    Image.new("RGB", (40, 30), (40, 120, 220)).save(cool)

    measured = run(warm)
    assert measured.returncode == 0, measured.stderr
    data = json.loads(measured.stdout)
    assert data["palette"][0]["share"] == 1.0 and data["warmth"] > 0.5, data

    tokens = run("--tokens", warm)
    assert tokens.returncode == 0 and "--bg: #" in tokens.stdout and "--accent: #" in tokens.stdout, tokens.stderr

    drift = run("--compare", warm, cool, "--board", board)
    assert drift.returncode == 0 and "cooler than the reference" in drift.stdout, drift.stdout + drift.stderr
    assert os.path.getsize(board) > 0

    assert run(os.path.join(tmp, "missing.png")).returncode != 0
    assert run("--nope").returncode != 0

print("PASS measure-image self-test")
