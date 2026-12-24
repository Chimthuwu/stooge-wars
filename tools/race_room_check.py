"""A real two-player race: two headless games joined through a local copy of the room relay.
Run from the project root (needs Python websockets and Godot): python tools/race_room_check.py"""

import asyncio, json, os, re, sys, websockets
from pathlib import Path

PORT = 18788
clients = {}
oversized = []
HOST_ONLY = {"arena", "bs", "cfg", "rules", "sync", "restart", "sc", "end", "ml", "vo", "vsync", "vd", "vx", "vr", "ia", "ie", "civ"}


async def relay(ws):
    i = len(clients) + 1
    await ws.send(json.dumps(dict(t="hi", id=i, slot=i - 1, host=1, peers=[dict(id=k, slot=k - 1) for k in clients])))
    for p in clients.values():
        await p.send(json.dumps(dict(t="join", id=i, slot=i - 1)))
    clients[i] = ws
    try:
        async for s in ws:
            m = json.loads(s)
            if len(s) > 4096:
                oversized.append(m["t"])
                continue
            if m["t"] in HOST_ONLY and i != 1:
                continue
            m["from"] = i
            for k, p in list(clients.items()):
                if k != i and m.get("to", k) == k:
                    await p.send(json.dumps(m))
    except websockets.exceptions.ConnectionClosed:
        pass
    finally:
        clients.pop(i, None)


async def run_game(i):
    folder = Path(".godot", f"race{i}").resolve()
    folder.mkdir(parents=True, exist_ok=True)
    log = Path(f".godot/race{i}.log")
    with open(log, "w") as out:
        p = await asyncio.create_subprocess_exec(
            "godot_console", "--headless", "--path", ".", "--script", "res://tools/race_room_check.gd",
            env=dict(os.environ, STOOGE_SERVER=f"ws://127.0.0.1:{PORT}/ws", APPDATA=str(folder)),
            stdout=out, stderr=out)
        try:
            await asyncio.wait_for(p.wait(), 600)
        except asyncio.TimeoutError:
            p.kill()
            await p.wait()
    return log.read_text(errors="replace")


async def main():
    async with websockets.serve(relay, "127.0.0.1", PORT, ping_interval=None):
        first = asyncio.create_task(run_game(1))
        while not clients:            # the host is whoever joins first
            await asyncio.sleep(0.2)
        logs = [await asyncio.gather(first, run_game(2))][0]
    passed = failed = 0
    errors = []
    facts = []
    for name, text in zip(("host", "guest"), logs):
        for line in text.splitlines():
            if line.startswith("CHECK"):
                print(name, line)
                passed += line.startswith("CHECK PASS")
                failed += line.startswith("CHECK FAIL")
            if "SCRIPT ERROR" in line:
                errors.append(f"{name}: {line}")
        if "RESULT race_room_check" not in text:
            errors.append(f"{name}: never finished\n" + text[-1500:])
        facts.append({k: re.findall(rf"^{k} (.*)$", text, re.M) for k in ("FIELD", "STANDINGS")})
    for key in ("FIELD", "STANDINGS"):
        same = facts[0][key] == facts[1][key] and facts[0][key] != []
        print("CHECK", "PASS" if same else "FAIL", f"both machines agree on {key}: {facts[0][key]} / {facts[1][key]}")
        passed += same
        failed += not same
    if oversized:
        errors.append(f"oversized packets: {set(oversized)}")
    for e in errors[:10]:
        print(e)
    failed += bool(errors)
    print(f"RESULT race_room passed={passed} failed={failed}")
    sys.exit(1 if failed or not passed else 0)


asyncio.run(main())
