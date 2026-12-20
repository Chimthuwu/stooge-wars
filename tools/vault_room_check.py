"""Run two headless clients against a loopback relay. Requires Python websockets 16."""

import asyncio, json, websockets, os, pathlib

peers = {}
next_id = 0


async def handle(ws):
    global next_id
    next_id += 1
    i = next_id
    await ws.send(
        json.dumps(
            dict(
                t="hi",
                id=i,
                slot=len(peers),
                host=min(peers, default=i),
                arena=-1,
                peers=[dict(id=k, slot=0) for k in peers],
            )
        )
    )
    for other in list(peers.values()):
        await other.send(json.dumps(dict(t="join", id=i, slot=1)))
    peers[i] = ws
    try:
        async for data in ws:
            m = json.loads(data)
            m["from"] = i
            for k, s in list(peers.items()):
                if k != i and m.get("to", k) == k:
                    await s.send(json.dumps(m))
    except websockets.ConnectionClosed:
        pass
    finally:
        del peers[i]
        for other in peers.values():
            await other.send(json.dumps(dict(t="leave", id=i)))


def process_request(connection, request):
    if request.path.startswith("/rooms"):
        return connection.respond(200, "[]")


async def run():
    async with websockets.serve(
        handle, "127.0.0.1", 0, process_request=process_request
    ) as server:
        port = server.sockets[0].getsockname()[1]
        jobs = []
        for role in ["host", "guest"]:
            app = pathlib.Path(".godot/room-" + role).resolve()
            app.mkdir(exist_ok=True)
            jobs.append(
                await asyncio.create_subprocess_exec(
                    os.getenv("GODOT", "../Godot/godot_console.exe"),
                    "--headless",
                    "--path",
                    ".",
                    "--script",
                    "res://tools/vault_room_check.gd",
                    "--",
                    role,
                    env=dict(
                        os.environ,
                        APPDATA=str(app),
                        STOOGE_SERVER=f"ws://127.0.0.1:{port}/ws",
                    ),
                    stdout=open(".godot/" + role + ".log", "w"),
                    stderr=asyncio.subprocess.STDOUT,
                )
            )
            if role == "host":
                for i in range(300):
                    if peers:
                        break
                    await asyncio.sleep(0.1)
        results = await asyncio.gather(*(p.wait() for p in jobs))
        for role in ["host", "guest"]:
            log = pathlib.Path(".godot/" + role + ".log").read_text(
                encoding="utf8", errors="replace"
            )
            print(role, log)
            if "RESULT room PASS" not in log or "SCRIPT ERROR" in log:
                raise SystemExit(1)
        if any(results):
            raise SystemExit(1)


asyncio.run(run())
