#!/usr/bin/env python3
"""Measure retained RSS after 100,000 synthetic MIME updates in a Linux PTY."""
import argparse
import fcntl
import os
import pty
import select
import signal
import struct
import tempfile
import termios
import time
from pathlib import Path

FIXTURE = """
local function marker(name)
	local f = assert(io.open(os.getenv("XDG_STATE_HOME") .. "/" .. name, "w"))
	f:close()
end

ya.async(function()
	ya.sleep(3)
	marker("before")
	ya.sleep(0.5)
	local part = string.rep("a", 200)
	for page = 0, 399 do
		local updates = {}
		for i = 1, 250 do
			updates[Url(string.format("/mime-benchmark/%d/%d/%s/%s.txt", page, i, part, part))] = "text/plain"
		end
		ya.emit("update_mimes", { updates = updates })
		ya.sleep(0.025)
	end
	ya.sleep(2)
	marker("after")
end)
"""


def measure(binary):
    with tempfile.TemporaryDirectory(prefix="molune-mime-rss-") as d:
        root = Path(d)
        config, files = root / "config", root / "files"
        config.mkdir()
        files.mkdir()
        (config / "molune.toml").write_text("[mgr]\nsplash=false\nshow_devices=false\n")
        (files / "entry.txt").write_text("benchmark")
        (config / "init.lua").write_text(FIXTURE)
        pid, fd = pty.fork()
        if pid == 0:
            fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 118, 944, 640))
            env = {k: os.environ[k] for k in ("PATH", "LANG") if k in os.environ}
            env.update(TERM="xterm-256color", HOME=d, MOLUNE_CONFIG_HOME=str(config),
                       XDG_STATE_HOME=d, XDG_CACHE_HOME=d, XDG_RUNTIME_DIR=d)
            os.execve(binary, [binary, str(files)], env)
        output = b""
        sent = False
        peak = 0

        def rss():
            data = Path(f"/proc/{pid}/status").read_text()
            return int(next(line for line in data.splitlines() if line.startswith("VmRSS:")).split()[1])

        def wait(marker, timeout):
            nonlocal output, sent, peak
            deadline = time.monotonic() + timeout
            while time.monotonic() < deadline:
                if (root / marker).exists():
                    return rss()
                if select.select([fd], [], [], 0.05)[0]:
                    output = (output + os.read(fd, 65536))[-65536:]
                    if not sent and (b"\x1b[0c" in output or b"\x1b[c" in output):
                        os.write(fd, b"\x1b[?1;2c")
                        sent = True
                peak = max(rss(), peak)
            raise RuntimeError(f"Timed out waiting for {marker}; {output[-2200:]!r}")

        try:
            before = wait("before", 30)
            after = wait("after", 300)
            print(f"{binary} before={before} KiB after={after} KiB peak={max(peak, after)} KiB growth={after - before} KiB")
        finally:
            os.kill(pid, signal.SIGTERM)
            os.waitpid(pid, 0)
            os.close(fd)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("binary", type=lambda path: str(Path(path).resolve()))
    measure(parser.parse_args().binary)
