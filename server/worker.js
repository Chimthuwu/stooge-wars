// Stooge Wars rooms: one Durable Object per room, relaying small JSON messages
// between up to six players, and one Lobby object that lists the rooms in use.
// Modelled on SkyJump3D's Cloudflare worker.
const MAX_ROOM = 6;
const MAX_PAYLOAD = 4096;
const FROM_SERVER_ONLY = new Set(['hi', 'join', 'leave', 'host', 'full', 'denied', 'pong']);
// Every message a client may send. Anything else is dropped here rather than relayed.
const CLIENT_TYPES = new Set([
  'ping', 's', 'bs', 'fx', 'hit', 'dead', 'portal', 'portal_clear', 'arena', 'cfg', 'rules', 'sync', 'restart', 'sc', 'end',
  'adm', 'admins',
  'cs', 'ce', 'cd', 'cr', 'mh', 'mm', 'ml',
  've', 'vl', 'vo', 'vsync', 'vt', 'vh', 'vd', 'vx', 'vr',
  'ia', 'ie', 'ih', 'is', 'civ',
]);
// Only the longest-standing player (the host) speaks for the match, the bots and the vehicles. The
// clients check this too; refusing here keeps a modified client from even reaching the others.
// Invasion co-op: `ia` is the host's alien bundle, `ie` its one-off events; `ih`/`is` are a
// client's shots and explosions for the host, who owns the aliens' health.
const HOST_ONLY = new Set(['arena', 'admins', 'bs', 'cfg', 'rules', 'sync', 'restart', 'sc', 'end', 'ml', 'vo', 'vsync', 'vd', 'vx', 'vr', 'ia', 'ie', 'civ']);
// Per connection: a bucket of messages that refills at RATE a second up to BURST. A full room at the
// normal rates sends about 20 position updates, 20 for each vehicle it drives and a few shots a second.
const RATE = 160;
const BURST = 320;

const clean = (name) => (name || '').toLowerCase().replace(/[^\w-]/g, '').slice(0, 24) || 'lobby';

async function digest(text) {
  const bytes = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

export class Room {
  constructor(ctx, env) { this.ctx = ctx; this.env = env; this.buckets = new Map(); }

  host() {
    const ids = this.players().map((p) => p.id);
    return ids.length ? Math.min(...ids) : 0;
  }

  // False when this connection has sent more than its share lately.
  allowed(id) {
    const now = Date.now();
    const bucket = this.buckets.get(id) ?? { tokens: BURST, at: now };
    bucket.tokens = Math.min(BURST, bucket.tokens + ((now - bucket.at) / 1000) * RATE);
    bucket.at = now;
    const ok = bucket.tokens >= 1;
    if (ok) bucket.tokens -= 1;
    this.buckets.set(id, bucket);
    return ok;
  }

  players(exceptId) {
    return this.ctx.getWebSockets()
      .filter((w) => w.readyState === 1)
      .map((w) => w.deserializeAttachment())
      .filter((a) => a && a.id !== exceptId);
  }

  async fetch(request) {
    const url = new URL(request.url);
    // Asked by the lobby: is anyone still here?
    if (url.pathname === '/info') {
      return Response.json({
        n: this.players().length,
        locked: Boolean(await this.ctx.storage.get('lock')),
        // Which map the host has picked, so the room list can say. -1 until they do.
        cv: (await this.ctx.storage.get('cv')) ?? 1,
        arena: (await this.ctx.storage.get('arena')) ?? -1,
        // 1 when the room plays Invasion co-op.
        iv: (await this.ctx.storage.get('iv')) ?? 0,
        zm: (await this.ctx.storage.get('zm')) ?? '',
      });
    }
    if (request.headers.get('Upgrade') !== 'websocket') return new Response('expected websocket', { status: 426 });
    const name = clean(url.searchParams.get('room'));
    const password = (url.searchParams.get('pw') || '').slice(0, 64);
    const given = password ? await digest(`${name}:${password}`) : '';
    const peers = this.players();
    // Whoever walks into an empty room decides whether it has a password.
    if (!peers.length) {
      if (given) await this.ctx.storage.put('lock', given);
      else await this.ctx.storage.delete('lock');
      // Last time's map is not this room's map.
      await this.ctx.storage.delete(['arena', 'cv', 'zm', 'iv']);
    }
    const lock = await this.ctx.storage.get('lock');
    const [client, server] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(server);
    const refuse = (t) => {
      server.send(JSON.stringify({ t }));
      server.close(1000, t);
      return new Response(null, { status: 101, webSocket: client });
    };
    if (lock && given !== lock) return refuse('denied');
    if (peers.length >= MAX_ROOM) return refuse('full');
    const used = new Set(peers.map((p) => p.slot));
    let slot = 0;
    while (used.has(slot)) slot++;
    const id = ((await this.ctx.storage.get('next')) ?? 0) + 1;
    await this.ctx.storage.put('next', id);
    server.serializeAttachment({ id, slot });
    // The longest-standing player picks the arena. An empty room starts afresh.
    const arena = peers.length ? (await this.ctx.storage.get('arena')) ?? -1 : -1;
    const host = Math.min(id, ...peers.map((p) => p.id));
    server.send(JSON.stringify({ t: 'hi', id, slot, host, arena, peers }));
    this.broadcast({ t: 'join', id, slot }, id);
    await this.env.LOBBY.get(this.env.LOBBY.idFromName('all')).fetch(`https://lobby/seen?room=${name}`);
    return new Response(null, { status: 101, webSocket: client });
  }

  broadcast(message, exceptId) {
    const data = JSON.stringify(message);
    for (const w of this.ctx.getWebSockets()) {
      const who = w.deserializeAttachment()?.id;
      if (who && who !== exceptId) { try { w.send(data); } catch { /* gone */ } }
    }
  }

  async webSocketMessage(socket, data) {
    const id = socket.deserializeAttachment()?.id;
    if (!id || typeof data !== 'string' || data.length > MAX_PAYLOAD) return;
    let m;
    try { m = JSON.parse(data); } catch { return; }
    if (!m || typeof m !== 'object' || Array.isArray(m) || typeof m.t !== 'string' || FROM_SERVER_ONLY.has(m.t)) return;
    if (!CLIENT_TYPES.has(m.t) || !this.allowed(id)) return;
    if (m.t === 'ping') { socket.send(JSON.stringify({ t: 'pong', at: Number(m.at) || 0 })); return; }
    const host = this.host();
    if (HOST_ONLY.has(m.t) && id !== host) return;
    m.from = id; // stamped here, so nobody can speak as somebody else
    // Only the host's choice counts, as it does for the other players.
    if (m.t === 'arena' && id === host) await this.ctx.storage.put({arena: m.a | 0, cv: m.cv | 0, iv: (m.iv | 0) || 0, zm: typeof m.zm === 'string' ? m.zm.slice(0, 48) : ''});
    if (m.to) {
      const target = this.ctx.getWebSockets().find((w) => w.deserializeAttachment()?.id === (m.to | 0));
      try { target?.send(JSON.stringify(m)); } catch { /* gone */ }
    } else this.broadcast(m, id);
  }

  webSocketClose(socket) { this.left(socket); }
  webSocketError(socket) { this.left(socket); }

  left(socket) {
    const id = socket.deserializeAttachment()?.id;
    if (!id) return;
    this.buckets.delete(id);
    const rest = this.players(id).map((p) => p.id);
    if (!rest.length) return;
    this.broadcast({ t: 'leave', id }, id);
    if (id < Math.min(...rest)) this.broadcast({ t: 'host', id: Math.min(...rest) }, id);
  }
}

// Remembers which room names have been used lately, and checks each one when asked,
// so a room that emptied (or crashed) simply drops off the list.
export class Lobby {
  constructor(ctx, env) { this.ctx = ctx; this.env = env; }

  async fetch(request) {
    const url = new URL(request.url);
    if (url.pathname === '/seen') {
      await this.ctx.storage.put(`room:${clean(url.searchParams.get('room'))}`, Date.now());
      return new Response('ok');
    }
    const known = await this.ctx.storage.list({ prefix: 'room:', limit: 100 });
    const rooms = await Promise.all([...known.keys()].map(async (key) => {
      const name = key.slice(5);
      const room = this.env.ROOMS.get(this.env.ROOMS.idFromName(name));
      const info = await (await room.fetch('https://room/info')).json();
      if (!info.n) await this.ctx.storage.delete(key);
      return { name, n: info.n, max: MAX_ROOM, locked: info.locked, arena: info.arena, cv: info.cv, iv: info.iv, zm: info.zm };
    }));
    return Response.json(
      { rooms: rooms.filter((r) => r.n).sort((a, b) => b.n - a.n || a.name.localeCompare(b.name)) },
      { headers: { 'access-control-allow-origin': '*', 'cache-control': 'no-store' } },
    );
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === '/rooms') return env.LOBBY.get(env.LOBBY.idFromName('all')).fetch('https://lobby/list');
    if (url.pathname !== '/ws') return new Response('Stooge Wars rooms');
    return env.ROOMS.get(env.ROOMS.idFromName(clean(url.searchParams.get('room')))).fetch(request);
  },
};
