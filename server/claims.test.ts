import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { once } from "node:events";
import { test } from "node:test";
import { WebSocket } from "ws";
import { advance, build, claim, createMatch, repair, transfer, VERSION } from "./rules.ts";

test("simultaneous arrival grants a single starter kit and returns the loser", () => {
  const match = createMatch("test", 0);
  advance(match);
  assert.equal(claim(match, 0, 0), "ACCEPTED");
  assert.equal(claim(match, 1, 0), "ACCEPTED");
  while (match.tick < 20) advance(match);
  assert.deepEqual(match.rooms[0], { id: 0, owner: 0, supplies: 24, charge: 8, integrity: 72,
    turret: 0, shutter: 1, generator: 1, revision: 0, repairReadyTick: 0, transferReadyTick: 0, empReadyTick: 0 });
  assert.equal(match.defenders[1].travel?.returning, true);
  while (match.tick < 40) advance(match);
  assert.equal(match.defenders[1].node, "Desk");
  assert.equal(match.defenders[1].travel, null);
  while (match.tick < 200) advance(match);
  assert.deepEqual(match.defenders.map(d => d.roomId), [0, 1]);
  assert.equal(match.phase, "defense");
  assert.equal(claim(match, 1, 2), "WRONG_PHASE");
});

test("two clients share combat, resume a purchase, and start a fresh rematch", { timeout: 75000 }, async t => {
  const server = spawn(process.execPath, ["server/main.ts"], {
    env: { ...process.env, HOST: "127.0.0.1", PORT: "0", RESULTS_DB: ":memory:" }, stdio: ["ignore", "pipe", "inherit"],
  });
  t.after(() => server.kill());
  const [line] = await once(server.stdout!, "data");
  const port = Number(line.toString().trim());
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
  await a.wait(m => m.type === "roster" && m.ready.every(Boolean));
  a.send({ type: "start" });
  const { match } = await a.wait(m => m.type === "state");
  for (const peer of [a, b]) peer.send({ type: "claim", matchId: match.id, roomId: 0, seq: 1 });
  for (const peer of [a, b]) assert.equal((await peer.wait(m => m.type === "receipt")).result, "ACCEPTED");
  const result = (m: any) => m.type === "state" && m.match.rooms[0].owner !== null;
  const [one, two] = await Promise.all([a.wait(result), b.wait(result)]);
  assert.deepEqual(one.match, two.match);
  assert.equal(one.match.defenders.filter((d: any) => d.roomId === 0).length, 1);

  const begun = await a.wait(m => m.type === "state" && m.match.phase === "defense");
  const roomId = begun.match.defenders[0].roomId;
  const purchase = { type: "build", matchId: match.id, itemId: "turret_1", seq: 2, revision: 0 };
  a.send(purchase);
  a.send(purchase);
  const built = (m: any) => m.type === "state" && m.match.rooms[roomId].turret === 1;
  const [owner, teammate] = await Promise.all([a.wait(built), b.wait(built)]);
  assert.deepEqual(owner.match, teammate.match);
  assert.equal(owner.match.rooms[roomId].revision, 1);
  assert.equal(owner.match.rooms[roomId].supplies, 8);
  assert.equal(owner.match.rooms[roomId].charge, 4);
  const hit = await a.wait(m => m.type === "state" && m.match.rooms.some((r: any) => r.owner !== null && r.integrity < 72));
  const damaged = hit.match.rooms.find((r: any) => r.owner !== null && r.integrity < 72);
  const defender = damaged.owner === 0 ? a : b;
  const seq = damaged.owner === 0 ? 3 : 2;
  defender.send({ type: "repair", matchId: match.id, seq });
  const repaired = await defender.wait(m => m.type === "receipt" && m.seq === seq);
  assert.equal(repaired.result, "ACCEPTED");
  const afterRepair = (m: any) => m.type === "state" && m.match.rooms[damaged.id].repairReadyTick > 0;
  const [first, second] = await Promise.all([a.wait(afterRepair), b.wait(afterRepair)]);
  assert.deepEqual(first.match, second.match);
  assert.equal(first.match.rooms[damaged.id].integrity, 72);

  const supportSeq = damaged.owner === 0 ? 4 : 3;
  const support = { type: "transfer", matchId: match.id, seq: supportSeq };
  a.send(support);
  a.send(support);
  assert.equal((await a.wait(m => m.type === "receipt" && m.seq === supportSeq)).result, "ACCEPTED");
  const sent = (m: any) => m.type === "state" && m.match.lastTransfer !== null;
  const [sentA, sentB] = await Promise.all([a.wait(sent), b.wait(sent)]);
  assert.deepEqual(sentA.match, sentB.match);
  assert.equal(sentA.match.lastTransfer.from, roomId);

  a.disconnect();
  await b.wait(m => m.type === "roster" && m.inMatch && m.connected[0] === false);
  const resumed = await client();
  resumed.send({ type: "resume", version: VERSION, code, token });
  const restoration = await resumed.wait(m => m.type === "resumed");
  assert.equal(restoration.seat, 0);
  assert.equal(restoration.match.id, match.id);
  assert.equal(restoration.match.defenders[0].roomId, roomId);
  assert.equal(restoration.match.rooms[roomId].revision, 1);
  assert.equal(restoration.nextSeq, supportSeq + 1);
  assert.deepEqual(restoration.match.lastTransfer, sentA.match.lastTransfer);
  assert.equal(restoration.match.rooms[roomId].transferReadyTick, sentA.match.lastTransfer.tick + 80);
  resumed.send(support);
  const replay = await resumed.wait(m => m.type === "receipt" && m.seq === supportSeq);
  assert.equal(replay.result, "ACCEPTED");

  const terminal = (m: any) => m.type === "state" && m.match.result !== null;
  const [endA, endB] = await Promise.all([resumed.wait(terminal), b.wait(terminal)]);
  assert.deepEqual(endA.match, endB.match);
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
  await resumed.wait(m => m.type === "roster" && !m.inMatch && m.ready.every(Boolean));
  resumed.send({ type: "start" });
  const fresh = await resumed.wait(m => m.type === "state" && m.match.id !== match.id);
  assert.equal(fresh.match.phase, "setup");
  assert.equal(fresh.match.rooms.length, 6);
  assert.ok(fresh.match.rooms.every((room: any) => room.owner === null && room.supplies === 0));
  resumed.send({ type: "claim", matchId: fresh.match.id, seq: 1, roomId: 0 });
  assert.equal((await resumed.wait(m => m.type === "receipt" && m.seq === 1)).result, "ACCEPTED");


});

test("defense production, upgrades and repairs use the authoritative room ledger", () => {
  const match = createMatch("economy", 0);
  assert.equal(build(match, 0, "turret_1", 0), "WRONG_PHASE");
  while (match.tick < 200) advance(match);
  const room = match.rooms[0];
  assert.equal(build(match, 0, "turret_1", 0), "ACCEPTED");
  assert.equal(build(match, 0, "turret_1", 0), "STALE_BUILD");
  assert.equal(build(match, 0, "turret_1", 1), "PREREQUISITE");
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
  assert.equal(room.integrity, 76);
  assert.equal(build(match, 0, "generator_2", 2), "ACCEPTED");
  while (match.tick < 220) advance(match);
  assert.deepEqual([room.supplies, room.charge], [103, 31]);
  match.tick = 3199;
  match.hunter!.travel = { to: "N", arrivalTick: 3201 };
  room.supplies = 159;
  room.charge = 39;
  advance(match);
  assert.deepEqual([room.supplies, room.charge], [160, 40]);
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
