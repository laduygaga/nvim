#!/usr/bin/env python3
"""Answer the few sway IPC requests ueberzugpp makes, using mango's mmsg."""

import glob
import json
import os
import re
import socket
import struct
import subprocess
import threading
import time

RUNTIME = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
SOCKET = os.path.join(RUNTIME, "ueberzug-mango.sock")
HEADER = struct.Struct("=6sII")
COMMAND, GET_OUTPUTS, GET_TREE = 0, 3, 4


def mmsg(*args):
    env = dict(os.environ)
    # tmux panes opened from another session may not have the variable
    if not os.path.exists(env.get("MANGO_INSTANCE_SIGNATURE", "")):
        socks = sorted(glob.glob(f"{RUNTIME}/mango-*.sock"), key=os.path.getmtime)
        env["MANGO_INSTANCE_SIGNATURE"] = socks[-1] if socks else ""
    out = subprocess.run(["mmsg", *args], env=env, capture_output=True, text=True)
    return json.loads(out.stdout) if args[0] == "get" else None


def outputs():
    focused = mmsg("get", "focusing-client") or {}
    return [
        {
            "name": m["name"],
            "focused": m["name"] == focused.get("monitor") or m["active"],
            "scale": m["scale"],
            "rect": {k: m[k] for k in ("x", "y", "width", "height")},
        }
        for m in mmsg("get", "all-monitors")["monitors"]
    ]


def node(client):
    return {
        "pid": client["pid"],
        "rect": {k: client[k] for k in ("x", "y", "width", "height")},
        "nodes": [],
        "floating_nodes": [],
    }


def tree():
    clients = mmsg("get", "all-clients")["clients"]
    # footclient windows share one pid; ueberzugpp takes the last node first
    clients.sort(key=lambda c: c["is_focused"])
    nodes = [node(c) for c in clients]
    # unless exactly one tmux client is attached, ueberzugpp searches by the
    # tmux server's process tree, which owns no window
    server = subprocess.run(
        ["tmux", "display", "-p", "#{pid}"], capture_output=True, text=True
    ).stdout.strip()
    # clients are sorted, so the last one is the focused window if there is one
    if server and clients:
        nodes.append({**node(clients[-1]), "pid": int(server)})
    return {"nodes": nodes, "floating_nodes": []}


def move(appid, x, y):
    # the image window may not be mapped yet
    for _ in range(50):
        for c in mmsg("get", "all-clients")["clients"]:
            if c["appid"] == appid:
                mmsg("dispatch", f"movewin,{x},{y}", f"client,{c['id']}")
                return
        time.sleep(0.02)


def command(payload):
    found = re.fullmatch(r'\[app_id="(.+)"\] move position (-?\d+) (-?\d+)', payload)
    if found:
        appid, x, y = found.groups()
        threading.Thread(target=move, args=(appid, x, y), daemon=True).start()
    # floating and focus rules live in mango's config.conf
    return [{"success": True}]


def serve(conn):
    with conn, conn.makefile("rb") as stream:
        while len(head := stream.read(HEADER.size)) == HEADER.size:
            magic, length, kind = HEADER.unpack(head)
            payload = stream.read(length).decode()
            if kind == COMMAND:
                reply = command(payload)
            elif kind == GET_OUTPUTS:
                reply = outputs()
            elif kind == GET_TREE:
                reply = tree()
            else:
                reply = {}
            body = json.dumps(reply).encode()
            conn.sendall(HEADER.pack(magic, len(body), kind) + body)


def main():
    probe = socket.socket(socket.AF_UNIX)
    if probe.connect_ex(SOCKET) == 0:
        return
    probe.close()
    if os.path.exists(SOCKET):
        os.unlink(SOCKET)
    server = socket.socket(socket.AF_UNIX)
    server.bind(SOCKET)
    server.listen()
    while True:
        conn, _ = server.accept()
        threading.Thread(target=serve, args=(conn,), daemon=True).start()


if __name__ == "__main__":
    main()
