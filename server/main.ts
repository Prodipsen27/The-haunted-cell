import { createServer } from "node:http";
import { randomBytes, randomInt, randomUUID } from "node:crypto";
import { guestHash, openResults } from "./results.ts";
import { WebSocketServer, WebSocket } from "ws";
import {
  advance, build, claim, repair, transfer, emp, hunt, steer, moveTo, toggleUnlatch, hunterSkill,
  createMatch, HUNTER_SEAT, SEAT_COUNT, VERSION, type Match,
} from "./rules.ts";

const LOBBY_WAIT_MS = 120_000;
const RESERVE_MS = 60_000;
type Receipt = { type: "receipt"; seq: number; action: string; result: string };
type Seat = {
  token: string; guest: string; peer: WebSocket | null; expiresAt: number; ready: boolean;
  nextSeq: number; lastReceipt?: Receipt; lastAction?: string;
};
type Lobby = { code: string; seats: (Seat | null)[]; host: number; solo: boolean; match: Match | null; resultSaved: boolean; nextSaveAttempt: number; deadline: number };
const results = openResults(process.env.RESULTS_DB ?? "results.sqlite");
const lobbies = new Map<string, Lobby>();
const http = createServer((req, res) => {
  if (req.url === "/health") res.end("ok");
  else res.writeHead(404).end();
});
const sockets = new WebSocketServer({ server: http, maxPayload: 4096 });
function send(peer: WebSocket | null, data: object) {
  if (peer?.readyState !== WebSocket.OPEN) return;
  if (peer.bufferedAmount > 65536) return peer.terminate();
  peer.send(JSON.stringify(data));
}
function broadcast(lobby: Lobby, data: object) {
  for (const seat of lobby.seats) if (seat) send(seat.peer, data);
}
function botSeats(lobby: Lobby) {
  return lobby.seats.flatMap((seat, id) => seat?.peer ? [] : [id]);
}
function roster(lobby: Lobby) {
  broadcast(lobby, { type: "roster", code: lobby.code, inMatch: lobby.match !== null,
    occupied: lobby.seats.map(seat => seat !== null),
    connected: lobby.seats.map(seat => !!seat?.peer),
    ready: lobby.seats.map(seat => !!seat?.ready), host: lobby.host,
    bots: lobby.match?.bots ?? [],
    remainingMs: lobby.deadline ? Math.max(0, lobby.deadline - performance.now()) : null });
}
function findSeat(lobby: Lobby, role: unknown, current = -1) {
  return lobby.seats.findIndex((slot, id) => (!slot || id === current) &&
    (role === "hunter" ? id === HUNTER_SEAT : role === "child" ? id < HUNTER_SEAT : true));
}
function release(lobby: Lobby, seat: number) {
  lobby.seats[seat] = null;
  if (lobby.match) lobby.match.bots = botSeats(lobby);
  if (lobby.seats.every(slot => slot === null) && (!lobby.match || lobby.resultSaved)) lobbies.delete(lobby.code);
  else if (lobby.host === seat) lobby.host = lobby.seats.findIndex(slot => !!slot?.peer);
}
function startRound(lobby: Lobby): boolean {
  const id = randomUUID();
  const humans = lobby.seats.filter(member => member?.peer && (member.ready || lobby.solo)) as Seat[];
  const guests = humans.map(member => member.guest);
  try {
    results.start(id, guests);
  } catch (error) {
    console.error("Could not register match", id, error);
    return false;
  }
  lobby.deadline = 0;
  for (const [index, member] of lobby.seats.entries()) {
    if (!member || humans.includes(member)) continue;
    release(lobby, index);
    send(member.peer, { type: "error", reason: "ROUND_STARTED_WITHOUT_YOU" });
    member.peer?.close();
  }
  lobby.match = createMatch(id, randomInt(HUNTER_SEAT), lobby.solo, botSeats(lobby), HUNTER_SEAT);
  lobby.resultSaved = false;
  lobby.nextSaveAttempt = 0;
  advance(lobby.match);
  broadcast(lobby, { type: "state", match: lobby.match });
  roster(lobby);
  return true;
}

function checkStart(lobby: Lobby) {
  if (!lobby.deadline || lobby.match) return;
  const ready = lobby.seats.filter(member => member?.peer && member.ready).length;
  if (performance.now() < lobby.deadline && ready < SEAT_COUNT) return;
  lobby.deadline = 0;
  if (ready && startRound(lobby)) return;
  if (ready) broadcast(lobby, { type: "error", reason: "MATCH_STORAGE_UNAVAILABLE" });
  roster(lobby);
}

const timer = setInterval(() => {
  const now = Date.now();
  for (const lobby of lobbies.values()) {
    for (const [index, seat] of lobby.seats.entries()) {
      if (seat && seat.peer === null && now >= seat.expiresAt) release(lobby, index);
    }
    checkStart(lobby);
    const match = lobby.match;
    if (!match || lobby.resultSaved) continue;
    if (!match.result) advance(match);
    if (match.result) {
      if (now < lobby.nextSaveAttempt) continue;
      try {
        results.finish(match, now);
        lobby.resultSaved = true;
      } catch (error) {
        console.error("Could not save result", match.id, error);
        lobby.nextSaveAttempt = now + 1000;
        continue;
      }
    }
    if (match.result || match.tick % 2 === 0) broadcast(lobby, { type: "state", match });
    if (lobby.resultSaved && lobby.seats.every(slot => slot === null)) lobbies.delete(lobby.code);
  }
}, 100);
const lastPong = new WeakMap<WebSocket, number>();
const heartbeat = setInterval(() => {
  const now = Date.now();
  for (const peer of sockets.clients) {
    if (now - (lastPong.get(peer) ?? 0) >= 6000) peer.terminate();
    else if (peer.readyState === WebSocket.OPEN) {
      peer.ping();
      send(peer, { type: "heartbeat" });
    }
  }
}, 2000);
sockets.on("close", () => { clearInterval(timer); clearInterval(heartbeat); });

sockets.on("connection", peer => {
  let lobby: Lobby | undefined;
  let seat = -1;
  let slot: Seat | undefined;
  lastPong.set(peer, Date.now());
  peer.on("pong", () => lastPong.set(peer, Date.now()));
  const error = (reason: string) => send(peer, { type: "error", reason });
  peer.on("error", () => peer.terminate());
  peer.on("message", raw => {
    let msg;
    try { msg = JSON.parse(raw.toString()); } catch { return error("BAD_JSON"); }
    if (!msg || typeof msg !== "object" || Array.isArray(msg)) return error("BAD_MESSAGE");
    if (!lobby || !slot) {
      if (msg.version !== VERSION) return error("VERSION_MISMATCH");
      if (msg.type === "resume") {
        const found = lobbies.get(msg.code);
        if (!found?.match || typeof msg.token !== "string") return error("RESUME_EXPIRED");
        const index = found.seats.findIndex(candidate => candidate?.token === msg.token &&
          (candidate.peer !== null || Date.now() < candidate.expiresAt));
        if (index === -1) return error("RESUME_EXPIRED");
        lobby = found;
        seat = index;
        slot = found.seats[index]!;
        const oldPeer = slot.peer;
        slot.peer = peer;
        slot.expiresAt = 0;
        oldPeer?.close(4001, "Session replaced");
        found.match.bots = botSeats(found);
        const state = found.match.result && !found.resultSaved
          ? { ...found.match, result: null, phase: "defense" }
          : found.match;
        send(peer, { type: "resumed", seat, nextSeq: slot.nextSeq, lastReceipt: slot.lastReceipt, match: state });
        return roster(lobby);
      }
      const guest = guestHash(msg.guestKey);
      if (!guest) return error("INVALID_GUEST");
      if (msg.type === "history") {
        try { send(peer, { type: "history", rounds: results.history(guest) }); }
        catch (error) {
          console.error("Could not read history", error);
          return error("HISTORY_UNAVAILABLE");
        }
        return;
      }
      if (msg.role !== undefined && !["child", "hunter", "either"].includes(msg.role)) return error("INVALID_ROLE");
      if (msg.type === "create" || msg.type === "solo") {
        let code: string;
        do { code = String(randomInt(100000, 1000000)); } while (lobbies.has(code));
        lobby = { code, seats: Array(SEAT_COUNT).fill(null), host: 0, solo: msg.type === "solo", match: null, resultSaved: false, nextSaveAttempt: 0, deadline: 0 };
        lobbies.set(code, lobby);
        seat = findSeat(lobby, msg.role === "hunter" ? "hunter" : lobby.solo ? "child" : msg.role);
        lobby.host = seat;
      } else if (msg.type === "join") {
        const found = lobbies.get(msg.code);
        if (found) checkStart(found);
        if (!found || found.match || found.solo) return error("ROOM_UNAVAILABLE");
        seat = findSeat(found, msg.role);
        if (seat === -1) return error(found.seats.every(Boolean) ? "ROOM_FULL" : "ROLE_UNAVAILABLE");
        lobby = found;
      } else return error("JOIN_FIRST");
      slot = { token: randomBytes(24).toString("hex"), guest, peer, expiresAt: 0, ready: false, nextSeq: 1 };
      lobby.seats[seat] = slot;
      send(peer, { type: "joined", seat, code: lobby.code, token: slot.token });
      if (lobby.solo) return startRound(lobby) ? undefined : error("MATCH_STORAGE_UNAVAILABLE");
      return roster(lobby);
    }
    checkStart(lobby);
    if (slot.peer !== peer || lobby.seats[seat] !== slot) return;
    if (msg.type === "leave") {
      release(lobby, seat);
      roster(lobby);
      return peer.close();
    }
    if (msg.type === "ready" && !lobby.match && typeof msg.value === "boolean") {
      slot.ready = msg.value;
      checkStart(lobby);
      if (!lobby.match) roster(lobby);
      return;
    }
    if (msg.type === "role" && !lobby.match && ["child", "hunter", "either"].includes(msg.role)) {
      const nextSeat = findSeat(lobby, msg.role, seat);
      if (nextSeat === -1) return error("ROLE_UNAVAILABLE");
      if (nextSeat !== seat) {
        lobby.seats[seat] = null;
        lobby.seats[nextSeat] = slot;
        if (lobby.host === seat) lobby.host = nextSeat;
        seat = nextSeat;
        slot.ready = false;
        send(peer, { type: "seat", seat });
      }
      return roster(lobby);
    }
    if (msg.type === "rematch" && lobby.resultSaved && lobby.match?.phase === "defense_complete" && msg.matchId === lobby.match.id) {
      lobby.match = null;
      lobby.deadline = performance.now() + LOBBY_WAIT_MS;
      for (const [index, member] of lobby.seats.entries()) {
        if (!member?.peer) release(lobby, index);
        else {
          member.ready = false;
          member.nextSeq = 1;
          member.lastReceipt = undefined;
          member.lastAction = undefined;
        }
      }
      if (lobby.solo) return startRound(lobby) ? undefined : error("MATCH_STORAGE_UNAVAILABLE");
      return roster(lobby);
    }
    if (msg.type === "start" && !lobby.match && seat === lobby.host && (!lobby.deadline || msg.immediate)) {
      lobby.deadline = msg.immediate ? performance.now() : performance.now() + LOBBY_WAIT_MS;
      checkStart(lobby);
      if (!lobby.match) roster(lobby);
      return;
    }
    if (msg.type === "steer" && lobby.match && lobby.match.id === msg.matchId) {
      steer(lobby.match, seat, msg.dx, msg.dy);
      return;
    }
    if ((msg.type === "claim" || msg.type === "move" || msg.type === "unlatch" || msg.type === "build" || msg.type === "repair" || msg.type === "transfer" || msg.type === "emp" || msg.type === "hunt" || msg.type === "skill") && lobby.match && lobby.match.id === msg.matchId) {
      const action = JSON.stringify([msg.type, msg.roomId, msg.itemId, msg.revision, msg.recipient, msg.tileX, msg.tileY, msg.x, msg.y, msg.evacuate, msg.skill]);
      if (msg.seq === slot.nextSeq - 1 && slot.lastReceipt) {
        if (action !== slot.lastAction) return error("SEQ_CONFLICT");
        return send(peer, slot.lastReceipt);
      }
      if (msg.seq !== slot.nextSeq) return error("EXPECTED_SEQUENCE");
      const match = lobby.match;
      const result = msg.type === "hunt" ? hunt(match, seat, msg.roomId)
        : msg.type === "skill" ? hunterSkill(match, seat, msg.skill)
        : msg.type === "move" ? moveTo(match, seat, msg.x, msg.y)
        : seat === HUNTER_SEAT ? "WRONG_ROLE"
        : msg.type === "claim" ? claim(match, seat, msg.roomId)
        : msg.type === "unlatch" ? toggleUnlatch(match, seat, Boolean(msg.evacuate))
        : msg.type === "build" ? build(match, seat, msg.itemId, msg.revision, msg.tileX, msg.tileY)
        : msg.type === "repair" ? repair(match, seat)
        : msg.type === "transfer" ? transfer(match, seat, msg.recipient)
        : emp(match, seat);
      slot.lastAction = action;
      slot.lastReceipt = { type: "receipt", seq: slot.nextSeq++, action: msg.type, result };
      send(peer, slot.lastReceipt);
      if (result === "ACCEPTED") broadcast(lobby, { type: "state", match });
      return;
    }
    error("ACTION_UNAVAILABLE");
  });
  peer.on("close", () => {
    if (!lobby || !slot || lobby.seats[seat] !== slot || slot.peer !== peer) return;
    if (lobby.match) {
      slot.peer = null;
      slot.expiresAt = Date.now() + RESERVE_MS;
      lobby.match.bots = botSeats(lobby);
    } else release(lobby, seat);
    roster(lobby);
  });
});
http.listen(Number(process.env.PORT ?? 8080), process.env.HOST ?? "127.0.0.1", () => {
  const address = http.address();
  if (address && typeof address !== "string") console.log(address.port);
});
