"""Start a packaged Linux server and two full application clients on loopback."""
import os
import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path

project = Path(__file__).resolve().parents[2]
server = Path(sys.argv[1]).resolve()
processes = []
with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
    sock.bind(("127.0.0.1", 0))
    port = str(sock.getsockname()[1])

with tempfile.TemporaryDirectory() as testdir:
    def launch(role, args):
        folder = Path(testdir) / role
        folder.mkdir()
        log = open(folder / "output.txt", "w+")
        proc = subprocess.Popen(args, cwd=project, stdout=log, stderr=subprocess.STDOUT,
                                env=dict(os.environ, HOME=str(folder)))
        processes.append((role, proc, folder, log))
        return proc, folder

    def wait_text(folder, target, timeout):
        start = time.monotonic()
        while time.monotonic() - start < timeout:
            lines = (folder / "output.txt").read_text().splitlines()
            for line in lines:
                if target in line:
                    return line
            time.sleep(0.1)
        raise TimeoutError(target)

    def verify():
        host, folder = launch("server", ["stdbuf", "-oL", str(server), "--headless", "--", "--server", "--port="+port])
        wait_text(folder, "UDP", 12)
        client = ["godot","--headless","--script","net/tests/client.gd","--",port]
        owner, folder = launch("owner", client + ["owner"])
        code = wait_text(folder, "CODE ", 12).split(" ")[1]
        guest, other = launch("guest", client + ["guest", code])
        assert owner.wait(timeout=135) == 0
        assert guest.wait(timeout=8) == 0
        results = [wait_text(f, "CLIENT PASS", 1) for f in (folder,other)]
        assert len({line.rsplit(" ",1)[0] for line in results}) == 1
        for role, proc, path, log in processes:
            assert "ERROR" not in (path / "output.txt").read_text()

    try:
        verify()
    finally:
        for role, proc, folder, log in processes:
            if proc.poll() is None:
                proc.terminate()
            proc.wait(timeout=5)
            log.close()
            print(role, (folder / "output.txt").read_text()[-1500:])
