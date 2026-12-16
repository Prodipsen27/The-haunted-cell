export const VERSION = "annex-8";
export const SETUP_END = 200;
export const DEFENSE_END = 3200;
const CHARGE_CAP = 40;
const TRANSFER_AMOUNT = 5;
const TRANSFER_COOLDOWN = 80;
export const EMP_COST = 6;
const EMP_DURATION = 30;
const EMP_COOLDOWN = 180;
const CATALOG = {
  turret_1: { slot: "turret", requires: 0, supplies: 16, charge: 4 },
  turret_2: { slot: "turret", requires: 1, supplies: 36, charge: 8 },
  shutter_2: { slot: "shutter", requires: 1, supplies: 28, charge: 6 },
  shutter_3: { slot: "shutter", requires: 2, supplies: 44, charge: 10 },
  generator_2: { slot: "generator", requires: 1, supplies: 32, charge: 5 },
} as const;
const SHUTTER_HP = [0, 72, 108, 152];
const EDGE_TICKS = 10;
const HUNTER_EDGE_TICKS = 15;
const HUNTER_MAX_HP = 180;
const JUNCTIONS = ["N", "E", "M", "Q", "W", "S"];
const GRAPH: Record<string, string[]> = {
  Desk: ["N", "S"], N: ["Desk", "E", "M", "R0"], E: ["N", "Q", "R1"],
  M: ["N", "R2", "W"], Q: ["E", "R3", "S"],
  W: ["Entrance", "M", "R4", "S"], S: ["Desk", "Q", "R5", "W"],
  Entrance: ["W"],
  ...Object.fromEntries(JUNCTIONS.map((junction, id) => ["R" + id, [junction]])),
};

type Travel = { route: string[]; arrivalTick: number; returning: boolean };
type Defender = { seat: number; node: string; roomId: number | null; travel: Travel | null };
type Room = { id: number; owner: number | null; supplies: number; charge: number; integrity: number;
  turret: number; shutter: number; generator: number; revision: number; repairReadyTick: number; transferReadyTick: number; empReadyTick: number };

type Hunter = {
  hp: number; node: string; state: "hunting" | "retreating" | "recovering";
  target: number | null; travel: { to: string; arrivalTick: number } | null;
  nextReview: number; retreats: number; recoveryTick: number; stunnedUntil: number;
};
type Result = "hunter_defeated" | "defenders_lost" | "extracted";

export type Match = {
  id: string; seed: number; tick: number; solo: boolean; phase: "setup" | "defense" | "defense_complete";
  hunter: Hunter | null; result: Result | null;
  lastTransfer: { from: number; to: number; tick: number } | null;
  catalog: typeof CATALOG; defenders: Defender[]; rooms: Room[];
};

function routeTo(target: string, start = "Desk", corridorsOnly = false): string[] {
  const paths = [[start]];
  const seen = new Set([start]);
  for (const path of paths) {
    const node = path.at(-1)!;
    if (node === target) return path;
    for (const next of GRAPH[node]) {
      if (seen.has(next) || (corridorsOnly && next !== "Entrance" && !JUNCTIONS.includes(next))) continue;
      seen.add(next);
      paths.push([...path, next]);
    }
  }
  throw new Error("Map contains an unreachable room");
}

export function createMatch(id: string, seed: number, solo = false): Match {
  return {
    id, seed, solo, tick: -1, phase: "setup", catalog: CATALOG, hunter: null, result: null, lastTransfer: null,
    defenders: [0, 1].map(seat => ({ seat, node: "Desk", roomId: null, travel: null })),
    rooms: JUNCTIONS.map((_, id) => ({ id, owner: null, supplies: 0, charge: 0, integrity: 0, turret: 0, shutter: 1, generator: 1, revision: 0, repairReadyTick: 0, transferReadyTick: 0, empReadyTick: 0 })),
  };
}

export function claim(match: Match, seat: number, roomId: number): string {
  if (match.phase !== "setup") return "WRONG_PHASE";
  if (!Number.isInteger(roomId) || !match.rooms[roomId]) return "INVALID_ROOM";
  const defender = match.defenders[seat];
  if (defender.travel || defender.roomId !== null || defender.node !== "Desk") return "BUSY";
  if (match.rooms[roomId].owner !== null) return "OCCUPIED";
  defender.travel = { route: routeTo("R" + roomId), arrivalTick: Math.max(0, match.tick) + EDGE_TICKS, returning: false };
  return "ACCEPTED";
}

function settle(defender: Defender, room: Room) {
  room.owner = defender.seat;
  room.supplies = 24;
  room.charge = 8;
  room.integrity = 72;
  defender.roomId = room.id;
  defender.node = "R" + room.id;
  defender.travel = null;
}

function activeRoom(match: Match, seat: number): Room | undefined {
  const id = match.defenders[seat]?.roomId;
  if (id == null) return;
  const room = match.rooms[id];
  if (room.owner === seat && room.integrity > 0) return room;
}

export function build(match: Match, seat: number, itemId: unknown, revision: unknown): string {
  if (match.phase !== "defense") return "WRONG_PHASE";
  const room = activeRoom(match, seat);
  if (!room) return "NOT_OWNER";
  if (room.revision !== revision) return "STALE_BUILD";
  if (typeof itemId !== "string" || !Object.hasOwn(CATALOG, itemId)) return "INVALID_ITEM";
  const item = CATALOG[itemId as keyof typeof CATALOG];
  if (room[item.slot] !== item.requires) return "PREREQUISITE";
  if (room.supplies < item.supplies || room.charge < item.charge) return "INSUFFICIENT";

  room.supplies -= item.supplies;
  room.charge -= item.charge;
  room[item.slot]++;
  room.revision++;
  if (item.slot === "shutter") room.integrity += SHUTTER_HP[room.shutter] - SHUTTER_HP[item.requires];
  return "ACCEPTED";
}

export function repair(match: Match, seat: number): string {
  if (match.phase !== "defense") return "WRONG_PHASE";
  const room = activeRoom(match, seat);
  if (!room) return "NOT_OWNER";
  const maximum = SHUTTER_HP[room.shutter];
  if (room.integrity === maximum) return "FULL_INTEGRITY";
  if (match.tick < room.repairReadyTick) return "COOLDOWN";
  if (room.supplies < 6) return "INSUFFICIENT";

  room.supplies -= 6;
  room.integrity = Math.min(maximum, room.integrity + 16);
  room.repairReadyTick = match.tick + 65;
  return "ACCEPTED";
}

export function transfer(match: Match, seat: number): string {
  if (match.phase !== "defense") return "WRONG_PHASE";
  const sender = activeRoom(match, seat);
  if (!sender) return "NOT_OWNER";
  const receiver = activeRoom(match, 1 - seat);
  if (!receiver) return "TEAMMATE_UNAVAILABLE";
  if (match.tick < sender.transferReadyTick) return "COOLDOWN";
  if (sender.charge < TRANSFER_AMOUNT) return "INSUFFICIENT";
  if (receiver.charge > CHARGE_CAP - TRANSFER_AMOUNT) return "CAPACITY";

  sender.charge -= TRANSFER_AMOUNT;
  receiver.charge += TRANSFER_AMOUNT;
  sender.transferReadyTick = match.tick + TRANSFER_COOLDOWN;
  match.lastTransfer = { from: sender.id, to: receiver.id, tick: match.tick };
  return "ACCEPTED";
}

export function emp(match: Match, seat: number): string {
  if (match.phase !== "defense") return "WRONG_PHASE";
  const room = activeRoom(match, seat);
  if (!room) return "NOT_OWNER";
  if (match.tick < room.empReadyTick) return "COOLDOWN";
  const hunter = match.hunter!;
  if (hunter.travel || hunter.target !== room.id || hunter.node !== JUNCTIONS[room.id] || hunter.state !== "hunting") {
    return "HUNTER_OUT_OF_RANGE";
  }
  if (match.tick < hunter.stunnedUntil) return "ALREADY_STUNNED";
  if (room.charge < EMP_COST) return "INSUFFICIENT";

  room.charge -= EMP_COST;
  room.empReadyTick = match.tick + EMP_COOLDOWN;
  hunter.stunnedUntil = match.tick + EMP_DURATION + 1;
  return "ACCEPTED";
}

function soloTeammate(match: Match) {
  const defender = match.defenders[1];
  if (match.phase === "setup") {
    if (match.tick < 30 || defender.travel || defender.roomId !== null) return;
    const playerDestination = match.defenders[0].travel?.route.at(-1);
    const room = match.rooms.find(candidate => candidate.owner === null && "R" + candidate.id !== playerDestination);
    if (room) claim(match, 1, room.id);
    return;
  }
  const room = activeRoom(match, 1);
  if (!room) return;
  if (room.integrity <= SHUTTER_HP[room.shutter] - 16 && repair(match, 1) === "ACCEPTED") return;
  if (room.integrity <= 28 && emp(match, 1) === "ACCEPTED") return;
  const order = Object.entries(CATALOG).find(([, item]) =>
    room[item.slot] === item.requires && room.supplies >= item.supplies && room.charge >= item.charge);
  if (order) build(match, 1, order[0], room.revision);
  else {
    const teammate = activeRoom(match, 0);
    if (room.charge >= 18 && teammate && teammate.charge < 6) transfer(match, 1);
  }
}

function moveHunter(hunter: Hunter, destination: string, tick: number) {
  const next = routeTo(destination, hunter.node, true)[1];
  if (next) hunter.travel = { to: next, arrivalTick: tick + HUNTER_EDGE_TICKS };
}

function advanceHunter(match: Match, hunter: Hunter) {
  const tick = match.tick;
  if (tick < hunter.stunnedUntil) return;
  if (hunter.travel) {
    if (tick < hunter.travel.arrivalTick) return;
    hunter.node = hunter.travel.to;
    hunter.travel = null;
  }
  if (hunter.state === "retreating") {
    if (hunter.node !== "Entrance") {
      moveHunter(hunter, "Entrance", tick);
      return;
    }
    hunter.state = "recovering";
    hunter.recoveryTick = tick + 30;
  }
  if (hunter.state === "recovering") {
    if (tick < hunter.recoveryTick) return;
    hunter.hp = Math.min(HUNTER_MAX_HP, hunter.hp + 65);
    hunter.state = "hunting";
  }
  if (hunter.target === null || match.rooms[hunter.target].integrity === 0 || tick >= hunter.nextReview) {
    let best = -Infinity;
    hunter.target = null;
    for (const room of match.rooms) {
      if (room.integrity === 0) continue;
      const distance = routeTo(JUNCTIONS[room.id], hunter.node, true).length - 1;
      const score = 12 - distance + (room.integrity * 2 <= SHUTTER_HP[room.shutter] ? 4 : 0) - 2 * room.turret;
      if (score <= best) continue;
      best = score;
      hunter.target = room.id;
    }
    hunter.nextReview = tick + 50;
  }
  if (hunter.target !== null) moveHunter(hunter, JUNCTIONS[hunter.target], tick);
}

function defensePulse(match: Match, hunter: Hunter) {
  for (const defender of match.defenders) {
    const room = activeRoom(match, defender.seat);
    if (!room) continue;
    room.supplies = Math.min(160, room.supplies + room.generator + 1);
    room.charge = Math.min(CHARGE_CAP, room.charge + room.generator);
  }
  if (hunter.travel) return;
  const room = match.rooms[JUNCTIONS.indexOf(hunter.node)];
  if (!room || room.integrity === 0) return;
  if (room.turret > 0 && room.charge > 0) {
    room.charge--;
    hunter.hp = Math.max(0, hunter.hp - (room.turret === 1 ? 4 : 7));
  }
  if (hunter.hp === 0 || hunter.state !== "hunting") return;
  if (hunter.hp <= 45 && hunter.retreats < 2) {
    hunter.state = "retreating";
    hunter.retreats++;
    hunter.target = null;
    return;
  }
  if (hunter.target !== room.id || match.tick < hunter.stunnedUntil) return;
  const erosion = match.tick >= 2600 ? 11 : match.tick >= 1400 ? 9 : 7;
  room.integrity = Math.max(0, room.integrity - erosion);
  if (room.integrity === 0) hunter.target = null;
}

export function advance(match: Match) {
  if (match.phase === "defense_complete") return;
  match.tick++;
  if (match.solo && match.tick % 10 === 0) soloTeammate(match);
  if (match.phase === "defense") {
    const hunter = match.hunter!;
    advanceHunter(match, hunter);
    if ((match.tick - SETUP_END) % 10 === 0) defensePulse(match, hunter);
    if (hunter.hp === 0) match.result = "hunter_defeated";
    else if (match.rooms.every(room => room.integrity === 0)) match.result = "defenders_lost";
    else if (match.tick === DEFENSE_END) match.result = "extracted";
    if (match.result) match.phase = "defense_complete";
    return;
  }
  const arrivals: Defender[] = [];
  for (const defender of match.defenders) {
    const travel = defender.travel;
    if (!travel || travel.arrivalTick !== match.tick) continue;
    travel.route.shift();
    defender.node = travel.route[0];
    if (travel.route.length > 1) travel.arrivalTick += EDGE_TICKS;
    else if (travel.returning) defender.travel = null;
    else arrivals.push(defender);
  }
  const first = (match.seed + match.tick) % 2;
  arrivals.sort((a, b) => Number(a.seat !== first) - Number(b.seat !== first));
  for (const defender of arrivals) {
    const room = match.rooms[Number(defender.node.slice(1))];
    if (room.owner === null) settle(defender, room);
    else defender.travel = { route: routeTo(defender.node).reverse(), arrivalTick: match.tick + EDGE_TICKS, returning: true };
  }
  if (match.tick === SETUP_END) {
    for (const defender of match.defenders) {
      if (defender.roomId === null) settle(defender, match.rooms.find(room => room.owner === null)!);
    }
    match.phase = "defense";
    match.hunter = { hp: HUNTER_MAX_HP, node: "Entrance", state: "hunting",
      target: null, travel: null, nextReview: 0, retreats: 0, recoveryTick: 0, stunnedUntil: 0 };
  }
}
