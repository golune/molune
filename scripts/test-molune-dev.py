#!/usr/bin/env python3
"""Exercise Molune workflows in a Linux pseudoterminal using debug binaries."""
import contextlib
import fcntl
import json
import os
from pathlib import Path
import pty
import select
import signal
import struct
import subprocess
import tempfile
import termios
import time

binary = str(Path("target/debug/molune").resolve())
cli = str(Path("target/debug/mo").resolve())
down = b"\x1b[B"

@contextlib.contextmanager
def app(root, config, settings, profile=None):
    config.mkdir(exist_ok=True)
    (config / "molune.toml").write_text(settings)
    env = {k: v for k, v in os.environ.items() if k not in
           ("KITTY_WINDOW_ID", "TERM_PROGRAM", "TMUX", "WAYLAND_DISPLAY", "DISPLAY", "MOLUNE_PROJECT_ROOT")}
    env.pop("MOLUNE_STARTUP_PROFILE", None)
    env.update(
        TERM="xterm-256color", MOLUNE_CONFIG_HOME=str(config), XDG_RUNTIME_DIR=str(config),
        XDG_STATE_HOME=str(config), YAZI_LOG="debug", YAZI_PID=str(os.getpid()),
    )
    if profile:
        env["MOLUNE_STARTUP_PROFILE"] = profile
    proc, fd = pty.fork()
    if proc == 0:
        fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 35, 110, 880, 560))
        os.execve(binary, [binary, "--client-id", env["YAZI_PID"], str(root)], env)

    queried = False
    def expect(token, seconds=7):
        nonlocal queried
        data = b""
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            if select.select([fd], [], [], .04)[0]:
                data += os.read(fd, 65536)
            if not queried and (b"\x1b[0c" in data or b"\x1b[c" in data):
                os.write(fd, b"\x1b]11;rgb:1010/2020/3030\x1b\\\x1b[?1;2c")
                queried = True
            if token in data:
                return data
        log = config / "molune" / "yazi.log"
        raise AssertionError((token, data[-1250:], log.read_text()[-6000:] if log.exists() else ""))

    def send(b):
        os.write(fd, b)
        time.sleep(.17)

    def mouse(button, x, y, end="M"):
        send(f"\x1b[<{button};{x};{y}{end}".encode())

    def status():
        return json.loads(subprocess.check_output([cli, "status"], env=env, timeout=5))

    try:
        yield expect, send, mouse, status
    finally:
        if not os.waitpid(proc, os.WNOHANG)[0]:
            os.kill(proc, signal.SIGTERM)
            os.waitpid(proc, 0)
        os.close(fd)

def selected(status, names):
    report = status()
    assert report["version"] == 1, report
    assert report["selection_count"] == len(names), report
    assert {Path(p).name for p in report["selection"]} == set(names), report

def main():
    settings = '[mgr]\nsplash=false\nshow_devices=false\npinned_folders=["~"]\n'
    with tempfile.TemporaryDirectory(prefix="molune-workflows-") as directory:
        base = Path(directory)
        source = base / "source"
        source.mkdir()
        folder = source / "alpha-dir"
        folder.mkdir()
        for name in ("bravo.txt", "charlie.txt", "delta.txt", "echo.txt"):
            (source / name).write_text("source " + name)
        config = base / "config"
        with app(source, config, settings) as (expect, send, mouse, status):
            startup = expect(b"echo.txt")
            time.sleep(.35)
            assert b"M O L U N E" not in startup
            selected(status, [])
            mouse(0, 25, 5)
            mouse(32, 52, 3)
            expect(b"48;2;63;76;89")
            mouse(0, 52, 3, "m")
            selected(status, ["alpha-dir", "bravo.txt"])
            mouse(16, 62, 5)
            mouse(48, 71, 3)
            mouse(16, 71, 3, "m")
            selected(status, ["alpha-dir", "bravo.txt", "charlie.txt"])
            mouse(0, 89, 5)
            mouse(32, 105, 3)
            send(b"\x1b")
            mouse(0, 105, 3, "m")
            selected(status, ["alpha-dir", "bravo.txt", "charlie.txt"])
            mouse(2, 27, 3)
            expect(b"\x1b[39mPin")
            for _ in range(3):
                send(down)
            send(b"\r")
            expect(b"alpha-dir")
            path = config / "molune" / "places.json"
            assert json.loads(path.read_text())["pins"] == [[list(os.fsencode(folder)), True]]
            send(b"q")
        with app(source, config, settings) as (expect, send, mouse, status):
            expect(b"echo.txt")
            time.sleep(.35)
            mouse(2, 7, 5)
            expect(b"Unpin")
            send(down + b"\r")
            expect(b"Place label")
            send(b"A useful place\r")
            expect(b"A useful place")
            stored = json.loads(path.read_text())
            assert stored["labels"] == [[list(os.fsencode(folder)), list(b"A useful place")]]

            mouse(2, 7, 5)
            expect(b"Unpin")
            send(down * 2 + b"\r")
            assert json.loads(path.read_text())["order"][0] == list(os.fsencode(folder))
            mouse(2, 7, 4)
            expect(b"Unpin")
            send(b"\r")
            assert json.loads(path.read_text())["pins"] == [[list(os.fsencode(folder)), False]]
            send(b"q")
        print("Places persistence, status JSON, palette tint, replace/add/cancel marquee passed", flush=True)

        (folder / "bravo.txt").write_text("original destination")
        with app(source, config, settings) as (expect, send, mouse, status):
            expect(b"echo.txt")
            time.sleep(.35)
            mouse(0, 45, 3)
            mouse(0, 45, 3, "m")
            mouse(16, 63, 3)
            mouse(16, 63, 3, "m")
            selected(status, ["bravo.txt", "charlie.txt"])
            send(b"C")
            mouse(0, 27, 3)
            mouse(0, 27, 3, "m")
            send(b"\r")
            expect(b"bravo")
            send(b"P")
            expect(b"Skip conflicts")
            send(down * 3 + b"\r")
            assert not (folder / "charlie.txt").exists()
            send(b"P")
            expect(b"Skip conflicts")
            send(b"\r")
            expect(b"completed")
            assert (folder / "bravo.txt").read_text() == "original destination"
            assert (folder / "charlie.txt").read_text() == "source charlie.txt"
            send(b"P")
            expect(b"Keep")
            send(down + b"\r")
            expect(b"completed")
            assert (folder / "bravo.txt").read_text() == "original destination"
            assert len(list(folder.glob("bravo*.txt"))) == 2
            send(b"P")
            expect(b"Replace")
            send(down * 2 + b"\r")
            expect(b"completed")
            assert (folder / "bravo.txt").read_text() == "source bravo.txt"
            assert (source / "bravo.txt").read_text() == "source bravo.txt"
            send(b"P")
            expect(b"Replace")
            updated = folder / "swap.tmp"
            updated.write_text("destination changed after review")
            updated.replace(folder / "bravo.txt")
            send(down * 2 + b"\r")
            expect(b"changed")
            assert (folder / "bravo.txt").read_text() == "destination changed after review"
            send(b"q")
        print("Conflict cancel/skip/keep/replace and source integrity passed", flush=True)

        with app(source, config, settings) as (expect, send, mouse, status):
            expect(b"echo.txt")
            time.sleep(.35)
            send(b"d")
            send(b"\r")
            selected(status, ["bravo.txt"])
            send(b"M")
            expect(b"Move 1")
            send(b"a")
            send(b"\r")
            send(b"\r")
            expect(b"bravo")
            send(b"M")
            expect(b"Skip")
            send(b"\r")
            assert (source / "bravo.txt").exists()
            assert (folder / "bravo.txt").read_text() == "destination changed after review"
            send(b"M")
            expect(b"Keep")
            send(down + b"\r")
            expect(b"completed")
            assert not (source / "bravo.txt").exists()
            assert any(child.read_text() == "source bravo.txt" for child in folder.glob("bravo*.txt"))
            send(b"q")
        print("Staged move retains skipped items and commits Keep both without overwrite", flush=True)
        (source / "bravo.txt").write_text("source bravo.txt")

        profiles = config / "profiles"
        profiles.mkdir()
        cache = base / "disabled-preview-cache"
        (profiles / "tty.toml").write_text(
            '[mgr]\nsplash = false\nmouse_events = []\nedit_places = false\n'
            f'[preview]\ncache_dir = "{cache}"\n'
        )
        path.write_text("ignored while Places editing is disabled")
        with app(source, config, settings.replace("splash=false", "splash=true"), "tty") as (expect, send, mouse, status):
            startup = expect(b"echo.txt")
            assert b"M O L U N E" not in startup and b"Places edits" not in startup
            assert not cache.exists()
            time.sleep(.35)
            send(b"\r")
            send(b"d")
            send(b"\r")
            selected(status, ["alpha-dir", "bravo.txt"])
            send(b"gp")
            expect(b"Places")
            send(b"\x1b")
            send(b"q")
        assert not cache.exists()
        print("Named profile, lazy preview cache and keyboard-only multi-selection passed", flush=True)


if __name__ == "__main__":
    main()
