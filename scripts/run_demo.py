"""Start the local REST/WS, gRPC, webhook worker and Flutter static preview."""

import os
import signal
import socket
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
processes = []


def listening(port):
    with socket.socket() as sock:
        return sock.connect_ex(("127.0.0.1", port)) == 0


def stop(*_):
    for process in processes:
        if process.poll() is None:
            process.send_signal(signal.SIGINT)
    for process in processes:
        try:
            process.wait(timeout=8)
        except subprocess.TimeoutExpired:
            process.terminate()
    sys.exit(0)


def main():
    env = {**os.environ, "DJANGO_SETTINGS_MODULE": "config.settings.development"}
    services = [
        (
            8000,
            [
                "uv",
                "run",
                "uvicorn",
                "config.asgi:application",
                "--app-dir",
                "src",
                "--host",
                "0.0.0.0",
                "--port",
                "8000",
            ],
            ROOT / "backend",
        ),
        (50051, ["uv", "run", "python", "manage.py", "grpcrunaioserver"], ROOT / "backend"),
        (5173, [sys.executable, "scripts/serve_web.py"], ROOT),
    ]
    for port, command, directory in services:
        if listening(port):
            print(f"Port {port} is already running; leaving its process alone.", flush=True)
        else:
            processes.append(subprocess.Popen(command, cwd=directory, env=env))
    processes.append(
        subprocess.Popen(
            ["uv", "run", "python", "manage.py", "demo_worker"], cwd=ROOT / "backend", env=env
        )
    )
    signal.signal(signal.SIGINT, stop)
    signal.signal(signal.SIGTERM, stop)
    print("Storefront: http://localhost:5173 | API: http://localhost:8000/api/docs", flush=True)
    for process in processes:
        process.wait()


if __name__ == "__main__":
    main()
