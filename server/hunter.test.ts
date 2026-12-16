import assert from "node:assert/strict";
import { test } from "node:test";
import { advance, claim, createMatch, emp, repair } from "./rules.ts";

function defense() {
  const match = createMatch("combat", 0);
  while (match.tick < 200) advance(match);
  return match;
}

test("the hunter travels the corridors, breaches both rooms and stops the match", () => {
  const match = defense();
  assert.equal(match.hunter!.node, "Entrance");
  while (match.tick < 240) advance(match);
  assert.deepEqual(match.rooms.slice(0, 2).map(r => r.integrity), [72, 72]);
  while (match.tick < 250) advance(match);
  assert.deepEqual(match.rooms.slice(0, 2).map(r => r.integrity), [65, 72]);
  while (match.rooms[0].integrity > 0 && match.tick < 500) advance(match);
  assert.equal(match.rooms[0].integrity, 0);
  const supplies = match.rooms[0].supplies;
  assert.equal(repair(match, 0), "NOT_OWNER");
  while (!match.result && match.tick < 600) advance(match);
  assert.equal(match.rooms[0].supplies, supplies);
  assert.equal(match.result, "defenders_lost");
  const finishedTick = match.tick;
  advance(match);
  assert.equal(match.tick, finishedTick);
});

test("turret fire consumes charge and defeats the hunter before erosion", () => {
  const match = defense();
  const room = match.rooms[0];
  room.integrity = 1;
  room.turret = 1;
  Object.assign(match.hunter!, { node: "N", hp: 4, target: 0, nextReview: 999 });
  match.tick = 209;
  advance(match);
  assert.equal(match.result, "hunter_defeated");
  assert.equal(room.integrity, 1);
  assert.equal(room.charge, 8);
});

test("low health interrupts erosion and heals only after retreat and recovery", () => {
  const match = defense();
  match.rooms[0].turret = 1;
  Object.assign(match.hunter!, { node: "N", hp: 49, target: 0, nextReview: 999 });
  match.tick = 209;
  advance(match);
  assert.equal(match.hunter!.state, "retreating");
  assert.equal(match.rooms[0].integrity, 72);
  while (match.tick < 285) advance(match);
  assert.equal(match.hunter!.hp, 45);
  advance(match);
  assert.equal(match.hunter!.hp, 110);
  assert.equal(match.hunter!.state, "hunting");
});

test("the final attack resolves before extraction", () => {
  for (const [integrity, result] of [[11, "defenders_lost"], [12, "extracted"]] as const) {
    const match = defense();
    match.rooms[0].integrity = integrity;
    match.rooms[1].integrity = 0;
    Object.assign(match.hunter!, { node: "N", target: 0, nextReview: 4000 });
    match.tick = 3199;
    advance(match);
    assert.equal(match.result, result);
  }
});

test("Door EMP denies out-of-range casts and buys three uninterrupted turret pulses", () => {
  const match = defense();
  const room = match.rooms[0];
  room.turret = 1;
  assert.equal(emp(match, 0), "HUNTER_OUT_OF_RANGE");
  assert.equal(room.charge, 8);
  Object.assign(match.hunter!, { node: "N", target: 0, nextReview: 999 });
  match.tick = 209;
  assert.equal(emp(match, 0), "ACCEPTED");
  assert.equal(room.charge, 2);
  assert.equal(emp(match, 0), "COOLDOWN");
  while (match.tick < 230) advance(match);
  assert.equal(room.integrity, 72);
  assert.equal(match.hunter!.hp, 168);
  while (match.tick < 240) advance(match);
  assert.equal(room.integrity, 65);
});

test("solo teammate claims, builds, and uses the shared room ledger", () => {
  const match = createMatch("solo", 0, true);
  while (match.tick < 210) advance(match);
  const id = match.defenders[1].roomId!;
  assert.notEqual(id, match.defenders[0].roomId);
  assert.equal(match.rooms[id].turret, 1);
  assert.equal(match.rooms[id].supplies, 10);
  assert.equal(match.rooms[id].charge, 5);
});

test("all six shelters can be claimed and attacked through the corridor graph", () => {
  for (let id = 0; id < 6; id++) {
    const match = createMatch("shelter-" + id, 0);
    assert.equal(match.rooms.length, 6);
    advance(match);
    assert.equal(claim(match, 0, 6), "INVALID_ROOM");
    assert.equal(claim(match, 0, id), "ACCEPTED");
    while (match.tick < 200) advance(match);
    assert.equal(match.defenders[0].roomId, id);
    const ally = match.defenders[1].roomId!;
    assert.notEqual(ally, id);
    match.rooms[ally].integrity = 0;
    const room = match.rooms[id];
    while (room.integrity === 72 && match.tick < 330) advance(match);
    assert.equal(room.integrity, 65);
  }
});
