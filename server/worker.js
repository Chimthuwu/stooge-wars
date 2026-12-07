// Stooge Wars rooms: one Durable Object per room, relaying small JSON messages
// between up to six players. Modelled on SkyJump3D's Cloudflare worker.
const MAX_ROOM = 6;
const MAX_PAYLOAD = 4096;
const FROM_SERVER_ONLY = new Set(['hi', 'join', 'leave', 'host', 'full']);

export class Room {
  constructor(ctx) { this.ctx = ctx; }

  async fetch(request) {
    if (request.headers.get('Upgrade') !== 'websocket') return new Response('expected websocket', { status: 426 });
    const live = this.ctx.getWebSockets().filter((w) => w.readyState === 1);
    const [client, server] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(server);
    if (live.length >= MAX_ROOM) {
      server.send(JSON.stringify({ t: 'full' }));
      server.close(1000, 'full');
      return new Response(null, { status: 101, webSocket: client });
    }
    const used = new Set(live.map((w) => w.deserializeAttachment()?.slot));
    let slot = 0;
    while (used.has(slot)) slot++;
    const id = ((await this.ctx.storage.get('next')) ?? 0) + 1;
    await this.ctx.storage.put('next', id);
    server.serializeAttachment({ id, slot });
    const peers = live.map((w) => w.deserializeAttachment()).filter(Boolean);
    // The longest-standing player picks the arena. An empty room starts afresh.
    const arena = peers.length ? (await this.ctx.storage.get('arena')) ?? -1 : -1;
    const host = Math.min(id, ...peers.map((p) => p.id));
    server.send(JSON.stringify({ t: 'hi', id, slot, host, arena, peers }));
    this.broadcast({ t: 'join', id, slot }, id);
    return new Response(null, { status: 101, webSocket: client });
  }

  broadcast(message, exceptId) {
    const data = JSON.stringify(message);
    for (const w of this.ctx.getWebSockets()) {
      if (w.deserializeAttachment()?.id !== exceptId) { try { w.send(data); } catch { /* gone */ } }
    }
  }

  async webSocketMessage(socket, data) {
    const id = socket.deserializeAttachment()?.id;
    if (!id || typeof data !== 'string' || data.length > MAX_PAYLOAD) return;
    let m;
    try { m = JSON.parse(data); } catch { return; }
    if (!m || typeof m.t !== 'string' || FROM_SERVER_ONLY.has(m.t)) return;
    m.from = id; // stamped here, so nobody can speak as somebody else
    if (m.t === 'arena') await this.ctx.storage.put('arena', m.a | 0);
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
    const rest = this.ctx.getWebSockets().map((w) => w.deserializeAttachment()?.id).filter((x) => x && x !== id);
    if (!rest.length) return;
    this.broadcast({ t: 'leave', id }, id);
    if (id < Math.min(...rest)) this.broadcast({ t: 'host', id: Math.min(...rest) }, id);
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname !== '/ws') return new Response('Stooge Wars rooms');
    const name = (url.searchParams.get('room') || 'lobby').toLowerCase().replace(/[^\w-]/g, '').slice(0, 24) || 'lobby';
    return env.ROOMS.get(env.ROOMS.idFromName(name)).fetch(request);
  },
};
