import assert from "node:assert/strict";
import { fork } from "node:child_process";
import { once } from "node:events";
import { test } from "node:test";
import { WebSocket } from "ws";
import {
  advance, build, claim, createMatch, hunt, repair, steer, toggleUnlatch, transfer,
  HUNTER_SEAT, VERSION,
} from "./rules.ts";

test("simultaneous claim arrival on 2D grid grants one starter kit and sends the loser back", () => {
  const match = createMatch("test", 0);
  advance(match);
  match.defenders[0].x = 21.5;
  match.defenders[0].y = 38.5;
  match.defenders[1].x = 21.5;
  match.defenders[1].y = 38.5;
  assert.equal(claim(match, 0, 4), "ACCEPTED");
  assert.equal(claim(match, 1, 4), "ACCEPTED");
  while (match.rooms[4].owner === null && match.tick < 120) advance(match);
  assert.notEqual(match.rooms[4].owner, null);
  const winner = match.rooms[4].owner!;
  const loser = 1 - winner;
  assert.equal(match.rooms[4].supplies, 24);
  assert.equal(match.rooms[4].charge, 8);
  assert.equal(match.rooms[4].integrity, 72);
  assert.equal(match.defenders[loser].roomId, null);
  while (match.tick < 200) advance(match);
  assert.equal(new Set(match.defenders.map(d => d.roomId)).size, 2);
  assert.equal(match.phase, "defense");
  assert.equal(claim(match, winner, 2), "ALREADY_SETTLED");
});

test("direct WASD steering into an open room claims it and spatial tile building places structures", () => {
  const match = createMatch("direct-steer", 0);
  advance(match);
  const def = match.defenders[0];
  def.x = 11.5;
  def.y = 12.5;
  assert.equal(steer(match, 0, -1, 0), "ACCEPTED");
  for (let i = 0; i < 10 && def.roomId === null; i++) advance(match);
  assert.equal(def.roomId, 0);
  assert.equal(match.rooms[0].owner, 0);
  assert.equal(match.rooms[0].perk, "steam");

  while (match.tick < 200) advance(match);
  const room = match.rooms[0];
  room.supplies = 150;
  room.charge = 35;
  assert.equal(build(match, 0, "turret_1", 0, 9, 12), "INVALID_TILE"); // doorway entry kept clear
  assert.equal(build(match, 0, "turret_1", 0, 8, 12), "ACCEPTED");
  assert.equal(build(match, 0, "turret_1", 1, 8, 12), "TILE_OCCUPIED");
  assert.equal(build(match, 0, "capacitor_1", 1, 8, 11), "ACCEPTED"); // adjacent to turret at (8,12)
  assert.equal(room.chargeCap, 55);
  assert.equal(room.structures.length, 2);
});

test("six defenders settle and the human hunter targets a shelter", () => {
  const match = createMatch("seven", 0, false, [], HUNTER_SEAT);
  advance(match);
  for (const defender of match.defenders) assert.equal(claim(match, defender.seat, 0), "ACCEPTED");
  while (match.tick < 200) advance(match);
  assert.equal(new Set(match.defenders.map(d => d.roomId)).size, HUNTER_SEAT);
  assert.equal(hunt(match, 0, 5), "WRONG_ROLE");
  assert.equal(hunt(match, HUNTER_SEAT, 6), "INVALID_ROOM");
  assert.equal(hunt(match, HUNTER_SEAT, 5), "ACCEPTED");
  while (match.rooms[5].integrity === 72) {
    assert.ok(match.tick < 340);
    advance(match);
  }
  assert.ok(match.rooms.slice(0, 5).every(room => room.integrity === 72));
  const sender = match.defenders[0].roomId!;
  const recipient = match.defenders[4].roomId!;
  const charge = match.rooms[recipient].charge;
  assert.equal(transfer(match, 0, 0), "INVALID_RECIPIENT");
  assert.equal(transfer(match, 0, 4), "ACCEPTED");
  assert.deepEqual(match.lastTransfer, { from: sender, to: recipient, tick: match.tick });
  assert.equal(match.rooms[recipient].charge, charge + 5);
});

test("corridor breaker restoration and emergency evacuation let defenders survive a breach", () => {
  const match = createMatch("evac-breaker", 0, false, [], 2);
  while (match.tick < 200) advance(match);
  match.breaker.trippedUntil = match.tick + 120;
  assert.equal(toggleUnlatch(match, 0, true), "ACCEPTED");
  assert.equal(match.defenders[0].unlatched, true);

  match.defenders[0].x = 21.5;
  match.defenders[0].y = 21.5;
  const beforeSupplies = match.rooms[0].supplies;
  advance(match);
  assert.equal(match.breaker.trippedUntil, 0);
  assert.equal(match.rooms[0].supplies, beforeSupplies + 18);

  Object.assign(match.hunter!, { x: 11.2, y: 12.5, target: 0 });
  match.rooms[0].integrity = 5;
  while (match.rooms[0].integrity > 0) advance(match);
  assert.equal(match.defenders[0].eliminated, false);
  assert.equal(claim(match, 0, 5), "ACCEPTED");
  match.defenders[0].x = 33.5;
  match.defenders[0].y = 32.5;
  advance(match);
  assert.equal(match.defenders[0].roomId, 5);
  assert.equal(match.rooms[5].owner, 0);
  assert.equal(match.rooms[5].supplies, 38); // Pantry cache perk
});

test("two clients share combat, resume a purchase, and start a fresh rematch", { timeout: 75000 }, async t => {
  const clock = `
    let offset = 0;
    const now = performance.now.bind(performance);
    performance.now = () => now() + offset;
    process.on("message", delta => { offset += delta; });
    const interval = globalThis.setInterval;
    globalThis.setInterval = (callback, delay, ...args) =>
      interval(callback, delay === 100 ? 4 : delay, ...args);
  `;
  const server = fork("server/main.ts", [], {
    execArgv: ["--import", "data:text/javascript," + encodeURIComponent(clock)],
    env: { ...process.env, HOST: "127.0.0.1", PORT: "0", RESULTS_DB: ":memory:" },
    stdio: ["ignore", "pipe", "inherit", "ipc"],
  });
  t.after(() => server.kill());
  const [port] = await Promise.race([
    once(server.stdout!, "data").then(([line]) => [Number(line.toString().trim())]),
    once(server, "exit").then(([code]) => { throw new Error("Test server exited before listening (" + code + ")"); }),
  ]);
  async function client() {
    const ws = new WebSocket("ws://127.0.0.1:" + port);
    const messages: any[] = [];
    ws.on("message", raw => messages.push(JSON.parse(raw.toString())));
    t.after(() => ws.terminate());
    await once(ws, "open");
    return {
      disconnect: () => ws.terminate(),
      send(data: object) { ws.send(JSON.stringify(data)); },
      async wait(predicate: (msg: any) => boolean) {
        for (let i = 0; i < 5500; i++) {
          const found = messages.find(predicate);
          if (found) return found;
          await new Promise(resolve => setTimeout(resolve, 10));
        }
        throw new Error("Expected message did not arrive");
      },
    };
  }
  const solo = await client();
  solo.send({ type: "solo", version: VERSION, guestKey: "d".repeat(64) });
  const alone = await solo.wait(m => m.type === "state");
  assert.equal(alone.match.solo, true);
  assert.equal(alone.match.phase, "setup");
  const botClaim = await solo.wait(m => m.type === "state" && m.match.defenders[1].roomId !== null);
  assert.equal(botClaim.match.rooms[botClaim.match.defenders[1].roomId].owner, 1);
  solo.disconnect();

  const a = await client();
  const b = await client();
  a.send({ type: "create", version: VERSION, guestKey: "a".repeat(64) });
  const { token } = await a.wait(m => m.type === "joined");
  const { code } = await a.wait(m => m.type === "roster");
  b.send({ type: "join", version: VERSION, code, guestKey: "b".repeat(64) });
  await b.wait(m => m.type === "joined");
  a.send({ type: "ready", value: true });
  b.send({ type: "ready", value: true });
  await a.wait(m => m.type === "roster" && m.ready.filter(Boolean).length === 2);
  a.send({ type: "start" });
  await a.wait(m => m.type === "roster" && m.remainingMs > 119_000);
  server.send(120_000);
  const { match } = await a.wait(m => m.type === "state");
  assert.deepEqual(match.bots, [2, 3, 4, 5, HUNTER_SEAT]);
  for (const peer of [a, b]) peer.send({ type: "claim", matchId: match.id, roomId: 4, seq: 1 });
  for (const peer of [a, b]) assert.equal((await peer.wait(m => m.type === "receipt")).result, "ACCEPTED");
  const result = (m: any) => m.type === "state" && m.match.rooms[4].owner !== null;
  const [one, two] = await Promise.all([a.wait(result), b.wait(result)]);
  assert.equal(one.match.defenders.filter((d: any) => d.roomId === 4).length, 1);
  assert.equal(two.match.rooms[4].owner, one.match.rooms[4].owner);

  const begun = await a.wait(m => m.type === "state" && m.match.phase === "defense");
  const roomId = begun.match.defenders[0].roomId;
  const purchase = { type: "build", matchId: match.id, itemId: "turret_1", seq: 2, revision: 0 };
  a.send(purchase);
  a.send(purchase);
  const built = (m: any) => m.type === "state" && m.match.rooms[roomId].turret === 1;
  const [owner, teammate] = await Promise.all([a.wait(built), b.wait(built)]);
  assert.equal(owner.match.rooms[roomId].revision, 1);
  assert.equal(teammate.match.rooms[roomId].revision, 1);

  await a.wait(m => m.type === "state" && m.match.rooms[roomId].revision >= 1 && m.match.rooms[roomId].charge >= 6);
  const supportSeq = 3;
  const support = { type: "transfer", matchId: match.id, seq: supportSeq, recipient: 1 };
  a.send(support);
  a.send(support);
  assert.equal((await a.wait(m => m.type === "receipt" && m.seq === supportSeq)).result, "ACCEPTED");
  const sent = (m: any) => m.type === "state" && m.match.lastTransfer !== null;
  const [sentA, sentB] = await Promise.all([a.wait(sent), b.wait(sent)]);
  assert.equal(sentA.match.lastTransfer.from, roomId);
  assert.deepEqual(sentA.match.lastTransfer, sentB.match.lastTransfer);

  a.disconnect();
  await b.wait(m => m.type === "roster" && m.inMatch && m.connected[0] === false);
  const resumed = await client();
  resumed.send({ type: "resume", version: VERSION, code, token });
  const restoration = await resumed.wait(m => m.type === "resumed");
  assert.equal(restoration.seat, 0);
  assert.equal(restoration.match.id, match.id);
  assert.equal(restoration.match.defenders[0].roomId, roomId);
  assert.equal(restoration.nextSeq, supportSeq + 1);
  resumed.send(support);
  const replay = await resumed.wait(m => m.type === "receipt" && m.seq === supportSeq);
  assert.equal(replay.result, "ACCEPTED");

  const terminal = (m: any) => m.type === "state" && m.match.result !== null;
  const [endA, endB] = await Promise.all([resumed.wait(terminal), b.wait(terminal)]);
  assert.equal(endA.match.result, endB.match.result);
  const history = await client();
  history.send({ type: "history", version: VERSION, guestKey: "a".repeat(64) });
  const recorded = await history.wait(m => m.type === "history");
  assert.equal(recorded.rounds.length, 1);
  assert.equal(recorded.rounds[0].id, match.id);
  assert.equal(recorded.rounds[0].outcome, endA.match.result);
  const stranger = await client();
  stranger.send({ type: "history", version: VERSION, guestKey: "c".repeat(64) });
  assert.deepEqual((await stranger.wait(m => m.type === "history")).rounds, []);

  resumed.send({ type: "rematch", matchId: match.id });
  await resumed.wait(m => m.type === "roster" && !m.inMatch && m.ready.every((ready: boolean) => !ready));
  resumed.send({ type: "ready", value: true });
  b.send({ type: "ready", value: true });
  await resumed.wait(m => m.type === "roster" && !m.inMatch && m.ready.filter(Boolean).length === 2);
  resumed.send({ type: "start", immediate: true });
  const fresh = await resumed.wait(m => m.type === "state" && m.match.id !== match.id);
  assert.equal(fresh.match.phase, "setup");
  assert.equal(fresh.match.rooms.length, 6);
  assert.ok(fresh.match.rooms.every((room: any) => room.owner === null && room.supplies === 0));

  const host = await client();
  host.send({ type: "create", version: VERSION, role: "hunter", guestKey: "1".repeat(64) });
  const hosted = await host.wait(m => m.type === "joined");
  assert.equal(hosted.seat, HUNTER_SEAT);
  const children = [];
  for (let seat = 0; seat < HUNTER_SEAT; seat++) {
    const child = await client();
    const join = { type: "join", version: VERSION, code: hosted.code, guestKey: String(seat + 2).repeat(64) };
    if (seat === 0) {
      child.send({ ...join, role: "hunter" });
      await child.wait(m => m.reason === "ROLE_UNAVAILABLE");
    }
    child.send(join);
    assert.equal((await child.wait(m => m.type === "joined")).seat, seat);
    children.push(child);
  }
  const overflow = await client();
  overflow.send({ type: "join", version: VERSION, code: hosted.code, guestKey: "8".repeat(64) });
  await overflow.wait(m => m.reason === "ROOM_FULL");
  host.send({ type: "start" });
  await host.wait(m => m.type === "roster" && m.remainingMs > 119_000);
  for (const peer of [host, ...children]) peer.send({ type: "ready", value: true });
  const states = await Promise.all([host, ...children].map(peer => peer.wait(m => m.type === "state")));
  for (const state of states) assert.deepEqual(state.match, states[0].match);
  assert.deepEqual(states[0].match.bots, []);
});

test("defense production, perks, upgrades and repairs use the authoritative room ledger", () => {
  const match = createMatch("economy", 0);
  assert.equal(build(match, 0, "turret_1", 0), "WRONG_PHASE");
  while (match.tick < 200) advance(match);
  const room = match.rooms[0];
  assert.equal(build(match, 0, "turret_1", 0), "ACCEPTED");
  assert.equal(build(match, 0, "turret_1", 0), "STALE_BUILD");
  assert.equal(build(match, 0, "turret_2", 1), "INSUFFICIENT");
  assert.equal(repair(match, 0), "FULL_INTEGRITY");
  while (match.tick < 210) advance(match);
  assert.deepEqual([room.supplies, room.charge], [10, 5]);

  room.integrity = 60;
  assert.equal(repair(match, 0), "ACCEPTED");
  assert.deepEqual([room.integrity, room.supplies, room.repairReadyTick], [72, 4, 275]);
  room.integrity = 40;
  assert.equal(repair(match, 0), "COOLDOWN");
  room.supplies = 160;
  room.charge = 40;
  assert.equal(build(match, 0, "shutter_2", 1), "ACCEPTED");
  assert.equal(room.integrity, 80);
  assert.equal(build(match, 0, "generator_2", 2), "ACCEPTED");
  while (match.tick < 220) advance(match);
  assert.deepEqual([room.supplies, room.charge], [103, 31]);
  match.tick = 3199;
  match.hunter!.x = 21.5;
  match.hunter!.y = 1.5;
  room.supplies = 199;
  room.charge = 39;
  advance(match);
  assert.deepEqual([room.supplies, room.charge], [200, 40]);
  assert.equal(match.phase, "defense_complete");
  advance(match);
  assert.equal(match.tick, 3200);
});

test("charge transfers commit both balances or neither, with per-seat cooldowns", () => {
  const match = createMatch("charge-sharing", 0);
  assert.equal(transfer(match, 0), "WRONG_PHASE");
  while (match.tick < 200) advance(match);
  const [sender, receiver] = match.rooms;
  sender.charge = 12;
  receiver.charge = 36;
  assert.equal(transfer(match, 0), "CAPACITY");
  assert.deepEqual([sender.charge, receiver.charge, sender.transferReadyTick], [12, 36, 0]);
  sender.charge = 4;
  receiver.charge = 35;
  assert.equal(transfer(match, 0), "INSUFFICIENT");
  sender.charge = 12;
  assert.equal(transfer(match, 0), "ACCEPTED");
  assert.deepEqual([sender.charge, receiver.charge, sender.transferReadyTick], [7, 40, 280]);
  assert.equal(transfer(match, 0), "COOLDOWN");
  assert.equal(transfer(match, 1), "ACCEPTED");
  assert.deepEqual([sender.charge, receiver.charge], [12, 35]);
  match.tick = 280;
  assert.equal(transfer(match, 0), "ACCEPTED");
  match.tick = 360;
  receiver.integrity = 0;
  assert.equal(transfer(match, 0), "TEAMMATE_UNAVAILABLE");
  assert.equal(transfer(match, 1), "NOT_OWNER");
});
