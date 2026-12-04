#!/usr/bin/env python3
"""Measure a Linux Molune development binary in a simulated terminal."""
import argparse
import fcntl
import os
from pathlib import Path
import pty
import select
import signal
import statistics
import struct
import tempfile
import termios
import time
import zlib


def png():
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    width, height = 1920, 1080
    row = b"\0" + bytes(range(240)) * (width * 3 // 240)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(row * height))
        + chunk(b"IEND", b"")
    )


def measure(binary, fixture, run, profile):
    config = run / "config"
    config.mkdir(parents=True)
    setting = "[mgr]\nsplash = false\n"
    if profile == "photos":
        setting += 'ratio = [1, 4, 3]\n[preview]\ncache_dir = ' + '"' + str(run / "previews") + '"\n'
    (config / "molune.toml").write_text(setting)

    pid, fd = pty.fork()
    if pid == 0:
        fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 118, 944, 640))
        env = {k: os.environ[k] for k in ("PATH", "LANG") if k in os.environ}
        env.update(
            TERM="xterm-256color", HOME=str(run), MOLUNE_CONFIG_HOME=str(config),
            XDG_STATE_HOME=str(run), XDG_CACHE_HOME=str(run), XDG_RUNTIME_DIR=str(run),
        )
        os.execve(binary, [binary, str(fixture)], env)

    status = Path(f"/proc/{pid}/status")
    peak = 0
    probe = False
    saw_sixel = False

    def sample():
        nonlocal peak
        fields = dict(line.split(":", 1) for line in status.read_text().splitlines() if ":" in line)
        rss = int(fields.get("VmRSS", "0").split()[0])
        peak = max(peak, rss)
        return rss, int(fields["Threads"])

    def wait(seconds, marker=None):
        nonlocal probe, saw_sixel
        end = time.monotonic() + seconds
        output = b""
        while time.monotonic() < end:
            if select.select([fd], [], [], min(0.015, max(0, end - time.monotonic())))[0]:
                try:
                    output = (output + os.read(fd, 65536))[-131072:]
                except OSError as err:
                    raise RuntimeError(f"{profile}: process exited: {output[-1800:]!r}") from err
            if b"\x1bP9;1q" in output:
                saw_sixel = True
            if not probe and (b"\x1b[0c" in output or b"\x1b[c" in output):
                answer = b"\x1b[6;16;8t\x1b[?1;4c" if profile == "photos" else b"\x1b[?1;2c"
                os.write(fd, answer)
                probe = True
            sample()
            if marker and marker in output:
                return time.monotonic()
        if marker:
            raise RuntimeError(f"{profile}: timed out waiting for {marker!r}: {output[-1200:]!r}")

    try:
        started = time.monotonic()
        startup = wait(10, b"entry-") - started
        wait(2)
        latencies = []
        for index in range(20):
            key = b"d" if index % 2 == 0 else b"a"
            started = time.monotonic()
            os.write(fd, key)
            latencies.append((wait(5, b"\x1b[?2026l") - started) * 1000)
            wait(0.15 if profile != "photos" else 0.3)
        wait(2)
        settled, threads = sample()
        if profile == "photos" and not saw_sixel:
            raise RuntimeError("photos: preview emitted no Sixel image")
        return peak, settled, threads, startup * 1000, sorted(latencies)[18]
    finally:
        os.kill(pid, signal.SIGTERM)
        os.waitpid(pid, 0)
        os.close(fd)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("binary", type=lambda path: str(Path(path).resolve()))
    parser.add_argument("--runs", type=int, default=3)
    args = parser.parse_args()

    with tempfile.TemporaryDirectory(prefix="molune-benchmark-") as directory:
        root = Path(directory)
        for profile, count in (("small", 170), ("large", 12000), ("photos", 24)):
            fixture = root / profile
            fixture.mkdir()
            image = png() if profile == "photos" else None
            for index in range(count):
                name = fixture / f"entry-{index:05d}"
                if image is not None:
                    name.with_suffix(".png").write_bytes(image)
                else:
                    name.with_suffix(".txt").touch()

            results = [measure(args.binary, fixture, root / f"{profile}-{i}", profile) for i in range(args.runs)]
            medians = [statistics.median(column) for column in zip(*results)]
            print(f"{profile}: raw={results}", flush=True)
            print(
                f"  median peak/settled KiB={medians[0]:.0f}/{medians[1]:.0f} "
                f"threads={medians[2]:.0f} first listing={medians[3]:.1f} ms "
                f"p95 key to first synchronized frame={medians[4]:.2f} ms",
                flush=True,
            )


if __name__ == "__main__":
    main()
