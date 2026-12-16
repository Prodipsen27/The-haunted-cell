import assert from "node:assert/strict";
import { test } from "node:test";
import {
  advance, build, claim, createMatch, emp, hunterSkill, repair, HUNTER_SEAT,
} from "./rules.ts";

function defense() {
  const match = createMatch("combat", 0);
  while (match.tick < 200) advance(match);
  return match;
}

test("the hunter navigates the 43x43 corridors, breaches both rooms and ends the match", () => {
  const match = defense();
  assert.deepEqual([match.hunter!.x, match.hunter!.y], [21.5, 1.5]);
  while (match.rooms[0].integrity === 72 && match.rooms[1].integrity === 72 && match.tick < 320) advance(match);
  assert.ok(match.rooms[0].integrity < 72 || match.rooms[1].integrity < 72);
  while (!match.result && match.tick < 900) advance(match);
  assert.equal(match.result, "defenders_lost");
  assert.equal(repair(match, 0), "WRONG_PHASE");
  const finishedTick = match.tick;
  advance(match);
  assert.equal(match.tick, finishedTick);
});

test("spatial turret fire with adjacent capacitor supercharge defeats the hunter before erosion", () => {
  const match = defense();
  const room = match.rooms[0];
  room.supplies = 100;
  room.charge = 20;
  assert.equal(build(match, 0, "turret_1", 0, 9, 11), "ACCEPTED");
  assert.equal(build(match, 0, "capacitor_1", 1, 8, 11), "ACCEPTED");
  room.integrity = 1;
  Object.assign(match.hunter!, { x: 11.5, y: 12.5, hp: 6, target: 0, nextReview: 999 });
  match.tick = 209;
  advance(match);
  assert.equal(match.result, "hunter_defeated");
  assert.equal(room.integrity, 1);
  assert.ok(match.events.some(e => e.kind === "shot" && e.supercharged === true && e.value === 6));
});

test("low health interrupts erosion and heals after retreating to the service entrance", () => {
  const match = defense();
  assert.equal(build(match, 0, "turret_1", 0, 9, 11), "ACCEPTED");
  Object.assign(match.hunter!, { x: 11.5, y: 12.5, hp: 48, target: 0, nextReview: 999 });
  match.tick = 209;
  advance(match);
  assert.equal(match.hunter!.state, "retreating");
  assert.equal(match.rooms[0].integrity, 72);
  while (match.hunter!.state !== "hunting" && match.tick < 400) advance(match);
  assert.equal(match.hunter!.state, "hunting");
  assert.equal(match.hunter!.hp, 115); // took one parting turret shot while fleeing out of range, then +75 heal
});

test("the final attack resolves before extraction", () => {
  for (const [integrity, result] of [[12, "defenders_lost"], [13, "extracted"]] as const) {
    const match = defense();
    match.rooms[0].integrity = integrity;
    match.rooms[1].integrity = 0;
    match.defenders[1].eliminated = true;
    Object.assign(match.hunter!, { x: 11.2, y: 12.5, target: 0, nextReview: 4000 });
    match.tick = 3199;
    advance(match);
    assert.equal(match.result, result);
  }
});

test("Door EMP uses Laundry steam discount and buys three uninterrupted turret pulses", () => {
  const match = defense();
  const room = match.rooms[0]; // Room 0 = Laundry (steam perk: EMP costs 4 charge)
  assert.equal(build(match, 0, "turret_1", 0, 9, 11), "ACCEPTED");
  assert.equal(emp(match, 0), "HUNTER_OUT_OF_RANGE");
  assert.equal(room.charge, 4);
  Object.assign(match.hunter!, { x: 11.5, y: 12.5, target: 0, nextReview: 999 });
  match.tick = 209;
  assert.equal(emp(match, 0), "ACCEPTED");
  assert.equal(room.charge, 0);
  assert.equal(emp(match, 0), "COOLDOWN");
  while (match.tick < 230) advance(match);
  assert.equal(room.integrity, 72);
  assert.equal(match.hunter!.hp, 168);
});

test("Hunter levels up from attacks and unlocks Jammer Roar and Corridor Blackout", () => {
  const match = createMatch("hunter-skills", 0, false, [], 2);
  while (match.tick < 200) advance(match);
  const hunter = match.hunter!;
  assert.equal(build(match, 0, "turret_1", 0, 9, 11), "ACCEPTED");
  Object.assign(hunter, { x: 11.5, y: 12.5, target: 0 });

  assert.equal(hunterSkill(match, 0, "lunge"), "WRONG_ROLE");
  assert.equal(hunterSkill(match, HUNTER_SEAT, "roar"), "LOCKED");
  assert.equal(hunterSkill(match, HUNTER_SEAT, "lunge"), "ACCEPTED");
  assert.ok(hunter.lungeUntil > match.tick);

  hunter.xp = 75;
  match.tick = 209;
  advance(match); // slash awards +8 XP -> 83 XP -> Level 2!
  assert.equal(hunter.level, 2);
  assert.equal(hunter.maxHp, 225);
  assert.equal(hunterSkill(match, HUNTER_SEAT, "roar"), "ACCEPTED");
  assert.ok(match.rooms[0].structures[0].jammedUntil > match.tick);

  hunter.xp = 180;
  match.tick = 219;
  advance(match); // level checks on next XP award -> Level 3!
  assert.equal(hunter.level, 3);
  assert.equal(hunterSkill(match, HUNTER_SEAT, "blackout"), "ACCEPTED");
  assert.ok(match.breaker.trippedUntil > match.tick);
});

test("solo teammate claims, builds spatial structures, and uses the shared room ledger", () => {
  const match = createMatch("solo", 0, true);
  while (match.tick < 210) advance(match);
  const id = match.defenders[1].roomId!;
  assert.notEqual(id, match.defenders[0].roomId);
  assert.equal(match.rooms[id].turret, 1);
  assert.equal(match.rooms[id].structures.length, 1);
});

test("all six shelters can be claimed and attacked on the 43x43 corridor map", () => {
  for (let id = 0; id < 6; id++) {
    const match = createMatch("shelter-" + id, 0);
    advance(match);
    assert.equal(claim(match, 0, 6), "INVALID_ROOM");
    assert.equal(claim(match, 0, id), "ACCEPTED");
    while (match.tick < 200) advance(match);
    assert.equal(match.defenders[0].roomId, id);
    const ally = match.defenders[1].roomId!;
    assert.notEqual(ally, id);
    match.rooms[ally].integrity = 0;
    match.defenders[1].eliminated = true;
    const room = match.rooms[id];
    while (room.integrity === 72 && match.tick < 420) advance(match);
    assert.ok(room.integrity < 72);
  }
});
