"""Integration test over loopback UDP, one Godot process per peer."""
from pathlib import Path
import os
import queue
import socket
import subprocess
import threading
import time
import sys

ROOT = Path(__file__).resolve().parents[2]


def run(dedicated: bool, delivery: bool = False) -> None:
    scene = "delivery" if delivery else "peer"
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock, socket.socket(
        socket.AF_INET, socket.SOCK_DGRAM
    ) as discovery:
        sock.bind(("127.0.0.1", 0))
        port = str(sock.getsockname()[1])
        discovery.bind(("127.0.0.1", 0))
        discovery_port = "0" if dedicated else str(discovery.getsockname()[1])

    peers = []
    statuses = queue.Queue()
    logs = []

    def start(role: str, *args: str):
        cmd = [os.environ.get("GODOT", "godot"), "--headless", "--path", str(ROOT),
               "--script", f"res://net/tests/{scene}.gd", "--", role, port, discovery_port, *args]
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                encoding="utf-8")
        peers.append(proc)

        def capture():
            for line in proc.stdout:
                line = line.rstrip()
                if line:
                    logs.append(line)
                    print(f"{role}: {line}", flush=True)
                    statuses.put(line)

        threading.Thread(target=capture, daemon=True).start()

    def await_line(prefix: str) -> str:
        timeout = time.monotonic() + 6
        while time.monotonic() < timeout:
            line = statuses.get(timeout=max(0.01, timeout - time.monotonic()))
            if line.startswith(prefix):
                return line
        raise TimeoutError(prefix)

    try:
        start("server" if dedicated else "host")
        if dedicated:
            await_line("LISTENING")
            start("owner")
        code = await_line("CODE ").split(" ")[1]
        assert len(code) == 5
        if not delivery:
            start("wrong", "AAAAA" if code != "AAAAA" else "BBBBB")
            await_line("REJECTED")
        start("guest", code)
        for peer in peers:
            assert peer.wait(timeout=170 if delivery else 17) == 0
        assert sum(line.startswith("PASS ") for line in logs) == (3 if dedicated else 2)
        assert not any("ERROR" in line or "FAIL" in line for line in logs)
        if delivery:
            assert any(line.startswith("REJOINED, AI ticks=") for line in logs)
            assert len({line.split(" pos=")[1].split(" grips=")[0]
                        for line in logs if line.startswith("PASS ")}) == 1
        else:
            assert "REJOINED" in logs and "PARTNER_GONE" in logs
    finally:
        for peer in peers:
            if peer.poll() is None:
                peer.terminate()
            peer.wait(timeout=5)


if __name__ == "__main__":
    if "--delivery" in sys.argv:
        run(True, delivery=True)
        print("Two-client sofa delivery passed.")
    else:
        run(True)
        run(False)
        print("Both dedicated and LAN tests passed.")
