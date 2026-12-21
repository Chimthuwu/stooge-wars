"""Run from project root with Python websockets, Godot, and optional --park."""

import sys
import asyncio, os, json, websockets
from pathlib import Path

clients = {}
oversized = []
park = "--park" in sys.argv


async def relay(ws):
    i = len(clients) + 1
    await ws.send(
        json.dumps(
            dict(
                t="hi",
                id=i,
                slot=i - 1,
                host=1,
                peers=[dict(id=k, slot=k - 1) for k in clients],
            )
        )
    )
    for p in clients.values():
        await p.send(json.dumps(dict(t="join", id=i, slot=i - 1)))
    clients[i] = ws
    try:
        async for s in ws:
            m = json.loads(s)
            if len(s) > 4096:
                oversized.append(m["t"])
                continue
            if m["t"] in ["ia", "arena", "sync", "cfg", "rules", "restart"] and i != 1:
                continue
            m["from"] = i
            for k, p in list(clients.items()):
                if k != i and m.get("to", k) == k:
                    await p.send(json.dumps(m))
    except websockets.exceptions.ConnectionClosed:
        pass
    finally:
        clients.pop(i, None)


async def test(i):
    folder = Path(".godot", f"room{i}").resolve()
    folder.mkdir(exist_ok=True)
    with open(f".godot/room{i}.log", "w") as out:
        p = await asyncio.create_subprocess_exec(
            "godot_console",
            "--headless",
            "--path",
            ".",
            "--script",
            "res://tools/zombie_room_check.gd",
            "--quit-after",
            "5500",
            env=dict(
                os.environ,
                STOOGE_TEST_PARK=str(int(park)),
                STOOGE_SERVER="ws://127.0.0.1:18787/ws",
                APPDATA=str(folder),
            ),
            stdout=out,
            stderr=out,
        )
        try:
            code = await asyncio.wait_for(p.wait(), 180)
        except asyncio.TimeoutError:
            p.kill()
            await p.wait()
            raise
    log = Path(f".godot/room{i}.log").read_text(errors="replace")
    print(log[-700:])
    return code == 0 and "RESULT " in log and "SCRIPT ERROR" not in log


async def main():
    async with websockets.serve(relay, "127.0.0.1", 18787, ping_interval=None):
        results = await asyncio.gather(test(1), test(2))
        if oversized or not all(results):
            raise SystemExit(f"Failure {results}, oversized packets {oversized}")


asyncio.run(main())
