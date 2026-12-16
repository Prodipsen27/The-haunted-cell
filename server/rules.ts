import { readFileSync } from "node:fs";

export const VERSION = "annex-10";
export const HUNTER_SEAT = 6;
export const SEAT_COUNT = HUNTER_SEAT + 1;
export const SETUP_END = 200;
export const DEFENSE_END = 3200;
export const CHARGE_CAP = 40;
const TRANSFER_AMOUNT = 5;
const TRANSFER_COOLDOWN = 80;
export const EMP_COST = 6;
const EMP_DURATION = 30;
const EMP_COOLDOWN = 180;

type MapFile = {
  grid_width: number;
  grid_height: number;
  grid: number[][];
  rooms: Array<{
    id: string;
    name: string;
    origin_tile: [number, number];
    door_tile: [number, number];
    interior_tiles: [number, number][];
  }>;
};

const MAP: MapFile = JSON.parse(
  readFileSync(new URL("../client/art/map24_43x43_grid.json", import.meta.url), "utf8"),
);
const W = MAP.grid_width;
const H = MAP.grid_height;
const GRID = MAP.grid;

export const PERKS = [
  { id: "steam", name: "Steam Vents", summary: "EMP costs 4 charge & chills Hunter near door" },
  { id: "radar", name: "Radar Array", summary: "+3 sight & reveals Hunter on attacks/skills" },
  { id: "turbine", name: "Hydro Turbine", summary: "+1 bonus charge every pulse" },
  { id: "medbay", name: "Med-Station", summary: "Repair +24 HP & heals crew inside" },
  { id: "blueprints", name: "Blueprints", summary: "15% supply discount on builds" },
  { id: "cache", name: "Supply Cache", summary: "+14 starting supplies & +1 supply/pulse" },
] as const;

export const CATALOG = {
  turret_1: { kind: "turret", slot: "turret", tier: 1, requires: 0, maxCount: 3, supplies: 16, charge: 4 },
  turret_2: { kind: "turret", slot: "turret", tier: 2, requires: 1, maxCount: 3, supplies: 34, charge: 8 },
  generator_1: { kind: "generator", slot: "generator", tier: 1, requires: 0, maxCount: 2, supplies: 22, charge: 4 },
  generator_2: { kind: "generator", slot: "generator", tier: 2, requires: 1, maxCount: 2, supplies: 32, charge: 5 },
  capacitor_1: { kind: "capacitor", slot: "capacitor", tier: 1, requires: 0, maxCount: 2, supplies: 24, charge: 6 },
  drone_1: { kind: "drone", slot: "drone", tier: 1, requires: 0, maxCount: 1, supplies: 26, charge: 6 },
  shutter_2: { kind: "shutter", slot: "shutter", tier: 2, requires: 1, maxCount: 1, supplies: 28, charge: 6 },
  shutter_3: { kind: "shutter", slot: "shutter", tier: 3, requires: 2, maxCount: 1, supplies: 44, charge: 10 },
} as const;

export type CatalogId = keyof typeof CATALOG;
export const SHUTTER_HP = [0, 72, 112, 164];
const HUNTER_LEVEL_XP = [0, 80, 180, 300];
export const HUNTER_LEVEL_HP = [0, 180, 225, 270, 320];
const HUNTER_LEVEL_DMG = [0, 8, 10, 13, 16];
const CRATE_SPOTS: [number, number][] = [
  [12.5, 15.5], [30.5, 15.5], [12.5, 26.5], [30.5, 26.5], [21.5, 6.5], [21.5, 36.5],
];

type RoomMeta = {
  id: number;
  door: [number, number];
  threshold: [number, number];
  entry: [number, number];
  interiorSet: Set<string>;
  buildList: [number, number][];
};

const tileKey = (x: number, y: number) => `${x},${y}`;
const TILE_TO_ROOM = new Map<string, { roomId: number; isDoor: boolean }>();

const ROOM_META: RoomMeta[] = MAP.rooms.map((raw, id) => {
  const [dx, dy] = raw.door_tile;
  TILE_TO_ROOM.set(tileKey(dx, dy), { roomId: id, isDoor: true });
  const interiorSet = new Set<string>();
  for (const [ix, iy] of raw.interior_tiles) {
    const k = tileKey(ix, iy);
    interiorSet.add(k);
    TILE_TO_ROOM.set(k, { roomId: id, isDoor: false });
  }
  const dirs: [number, number][] = [[-1, 0], [1, 0], [0, -1], [0, 1]];
  const threshold = dirs.map(([ox, oy]) => [dx + ox, dy + oy] as [number, number])
    .find(([nx, ny]) => GRID[ny]?.[nx] === 1) ?? [dx, dy];
  const entry = dirs.map(([ox, oy]) => [dx + ox, dy + oy] as [number, number])
    .find(([nx, ny]) => interiorSet.has(tileKey(nx, ny)) && (nx === dx || ny === dy) && nx !== dx) ?? raw.interior_tiles[0];
  const entryKey = tileKey(entry[0], entry[1]);
  const buildList = [...raw.interior_tiles]
    .filter(([ix, iy]) => tileKey(ix, iy) !== entryKey)
    .sort((a, b) => Math.hypot(a[0] - dx, a[1] - dy) - Math.hypot(b[0] - dx, b[1] - dy));
  return { id, door: [dx, dy], threshold, entry, interiorSet, buildList };
});

export type StructureKind = "turret" | "generator" | "capacitor" | "drone";
export type Structure = {
  id: number;
  kind: StructureKind;
  tier: number;
  x: number;
  y: number;
  jammedUntil: number;
};

export type Goal = { x: number; y: number; claimRoom?: number };
export type Defender = {
  seat: number;
  x: number;
  y: number;
  vx: number;
  vy: number;
  fx: number;
  fy: number;
  hp: number;
  eliminated: boolean;
  roomId: number | null;
  insideRoom: number | null;
  unlatched: boolean;
  carrySupplies: number;
  carryCharge: number;
  goal: Goal | null;
};

export type Room = {
  id: number;
  perk: string;
  owner: number | null;
  supplies: number;
  charge: number;
  chargeCap: number;
  integrity: number;
  maxIntegrity: number;
  turret: number;
  shutter: number;
  generator: number;
  capacitor: number;
  drone: number;
  structures: Structure[];
  nextStructureId: number;
  revision: number;
  repairReadyTick: number;
  transferReadyTick: number;
  empReadyTick: number;
};

export type HunterSkill = "lunge" | "roar" | "blackout";
export type Hunter = {
  x: number;
  y: number;
  vx: number;
  vy: number;
  fx: number;
  fy: number;
  hp: number;
  maxHp: number;
  xp: number;
  level: number;
  state: "hunting" | "retreating" | "recovering";
  target: number | null;
  goal: { x: number; y: number } | null;
  nextReview: number;
  retreats: number;
  recoveryTick: number;
  stunnedUntil: number;
  attackReadyTick: number;
  lungeUntil: number;
  lungeReadyTick: number;
  roarUntil: number;
  roarReadyTick: number;
  blackoutReadyTick: number;
};

export type WorldEvent = {
  tick: number;
  kind: "shot" | "slash" | "body_hit" | "emp" | "roar" | "blackout" | "breaker_fixed" | "crate" | "breach" | "evac";
  x: number;
  y: number;
  tx?: number;
  ty?: number;
  value?: number;
  supercharged?: boolean;
};

export type Result = "hunter_defeated" | "defenders_lost" | "extracted";

export type Match = {
  id: string;
  seed: number;
  tick: number;
  solo: boolean;
  phase: "setup" | "defense" | "defense_complete";
  bots: number[];
  hunter: Hunter | null;
  result: Result | null;
  lastTransfer: { from: number; to: number; tick: number } | null;
  breaker: { x: number; y: number; trippedUntil: number };
  crates: Array<{ id: number; x: number; y: number }>;
  nextCrateId: number;
  radarUntil: number;
  events: WorldEvent[];
  catalog: typeof CATALOG;
  defenders: Defender[];
  rooms: Room[];
};

function emit(match: Match, event: Omit<WorldEvent, "tick">) {
  match.events.push({ tick: match.tick, ...event });
}

export function itemSuppliesCost(room: Room, base: number): number {
  return room.perk === "blueprints" ? Math.max(1, Math.floor(base * 0.85)) : base;
}

export function empChargeCost(room: Room): number {
  return room.perk === "steam" ? 4 : EMP_COST;
}

function syncRoomCounts(room: Room) {
  room.turret = room.structures.reduce((best, s) => (s.kind === "turret" ? Math.max(best, s.tier) : best), 0);
  const auxGen = room.structures.filter(s => s.kind === "generator");
  room.capacitor = room.structures.filter(s => s.kind === "capacitor").length;
  room.drone = room.structures.filter(s => s.kind === "drone").length;
  room.chargeCap = CHARGE_CAP + room.capacitor * 15;
  if (auxGen.some(s => s.tier >= 2) && room.generator < 2) room.generator = 2;
  room.maxIntegrity = SHUTTER_HP[room.shutter];
}

function canDefenderWalk(match: Match, defender: Defender, tx: number, ty: number): boolean {
  if (tx < 0 || ty < 0 || tx >= W || ty >= H) return false;
  const cell = GRID[ty][tx];
  if (cell === 0) return false;
  if (cell === 1 || cell === 4 || cell === 5) return true;
  const tag = TILE_TO_ROOM.get(tileKey(tx, ty));
  if (!tag) return true;
  const room = match.rooms[tag.roomId];
  if (room.owner === null || room.integrity <= 0) return true;
  if (room.owner === defender.seat) {
    if (!tag.isDoor) return true;
    return defender.insideRoom !== room.id || defender.unlatched;
  }
  const ownerDef = match.defenders[room.owner];
  return Boolean(ownerDef?.unlatched);
}

function canHunterWalk(match: Match, tx: number, ty: number): boolean {
  if (tx < 0 || ty < 0 || tx >= W || ty >= H) return false;
  const cell = GRID[ty][tx];
  if (cell === 0) return false;
  if (cell === 1 || cell === 4 || cell === 5) return true;
  const tag = TILE_TO_ROOM.get(tileKey(tx, ty));
  if (!tag) return false;
  const room = match.rooms[tag.roomId];
  return room.owner !== null && room.integrity <= 0;
}

function bfsNextCenter(
  fromX: number,
  fromY: number,
  toX: number,
  toY: number,
  walkable: (tx: number, ty: number) => boolean,
): [number, number] | null {
  const sx = Math.floor(fromX);
  const sy = Math.floor(fromY);
  const gx = Math.floor(toX);
  const gy = Math.floor(toY);
  if (sx === gx && sy === gy) return [toX, toY];
  const startKey = sy * W + sx;
  const goalKey = gy * W + gx;
  const queue = [startKey];
  const firstStep = new Map<number, number>([[startKey, startKey]]);
  const dirs = [[0, -1], [1, 0], [0, 1], [-1, 0]];
  for (let head = 0; head < queue.length; head++) {
    const cur = queue[head];
    const cx = cur % W;
    const cy = Math.floor(cur / W);
    for (const [ox, oy] of dirs) {
      const nx = cx + ox;
      const ny = cy + oy;
      const nk = ny * W + nx;
      if (firstStep.has(nk)) continue;
      if (nk !== goalKey && !walkable(nx, ny)) continue;
      if (nk === goalKey && !walkable(nx, ny)) continue;
      const step = cur === startKey ? nk : firstStep.get(cur)!;
      if (nk === goalKey) return [(step % W) + 0.5, Math.floor(step / W) + 0.5];
      firstStep.set(nk, step);
      queue.push(nk);
    }
  }
  return null;
}

function slideMove(
  x: number,
  y: number,
  dx: number,
  dy: number,
  speed: number,
  walkable: (tx: number, ty: number) => boolean,
): [number, number] {
  const len = Math.hypot(dx, dy);
  if (len < 0.001) return [x, y];
  const stepX = (dx / len) * speed;
  const stepY = (dy / len) * speed;
  const r = 0.24;
  const fits = (px: number, py: number) =>
    walkable(Math.floor(px - r), Math.floor(py - r)) &&
    walkable(Math.floor(px + r), Math.floor(py - r)) &&
    walkable(Math.floor(px - r), Math.floor(py + r)) &&
    walkable(Math.floor(px + r), Math.floor(py + r));

  let nx = x;
  let ny = y;
  if (fits(nx + stepX, ny)) nx += stepX;
  if (fits(nx, ny + stepY)) ny += stepY;
  return [nx, ny];
}

export function createMatch(
  id: string,
  seed: number,
  solo = false,
  bots = solo ? [1, HUNTER_SEAT] : [HUNTER_SEAT],
  defenderCount = 2,
): Match {
  return {
    id,
    seed,
    solo,
    bots,
    tick: -1,
    phase: "setup",
    catalog: CATALOG,
    hunter: null,
    result: null,
    lastTransfer: null,
    breaker: { x: 21.5, y: 21.5, trippedUntil: 0 },
    crates: [],
    nextCrateId: 1,
    radarUntil: 0,
    events: [],
    defenders: Array.from({ length: defenderCount }, (_, seat) => ({
      seat,
      x: 20.5 + (seat % 3),
      y: 38.5 + (Math.floor(seat / 3) % 2),
      vx: 0,
      vy: 0,
      fx: 0,
      fy: -1,
      hp: 100,
      eliminated: false,
      roomId: null,
      insideRoom: null,
      unlatched: false,
      carrySupplies: 0,
      carryCharge: 0,
      goal: null,
    })),
    rooms: ROOM_META.map((meta, roomId) => ({
      id: roomId,
      perk: PERKS[roomId].id,
      owner: null,
      supplies: 0,
      charge: 0,
      chargeCap: CHARGE_CAP,
      integrity: 0,
      maxIntegrity: SHUTTER_HP[1],
      turret: 0,
      shutter: 1,
      generator: 1,
      capacitor: 0,
      drone: 0,
      structures: [],
      nextStructureId: 1,
      revision: 0,
      repairReadyTick: 0,
      transferReadyTick: 0,
      empReadyTick: 0,
    })),
  };
}

function settle(match: Match, defender: Defender, room: Room) {
  const firstClaim = room.owner === null && room.integrity === 0 && room.revision === 0;
  room.owner = defender.seat;
  if (firstClaim) {
    room.supplies = (room.perk === "cache" ? 38 : 24) + defender.carrySupplies;
    room.charge = Math.min(room.chargeCap, 8 + defender.carryCharge);
    room.integrity = SHUTTER_HP[1];
    room.maxIntegrity = SHUTTER_HP[1];
  } else {
    room.supplies = Math.min(200, room.supplies + defender.carrySupplies);
    room.charge = Math.min(room.chargeCap, room.charge + defender.carryCharge);
  }
  defender.carrySupplies = 0;
  defender.carryCharge = 0;
  defender.roomId = room.id;
  defender.insideRoom = room.id;
  defender.unlatched = false;
  defender.vx = 0;
  defender.vy = 0;
  defender.goal = null;
  const [ex, ey] = ROOM_META[room.id].entry;
  if (!ROOM_META[room.id].interiorSet.has(tileKey(Math.floor(defender.x), Math.floor(defender.y)))) {
    defender.x = ex + 0.5;
    defender.y = ey + 0.5;
  }
}

function activeRoom(match: Match, seat: number): Room | undefined {
  const def = match.defenders[seat];
  if (!def || def.eliminated || def.roomId === null) return;
  const room = match.rooms[def.roomId];
  if (room && room.owner === seat && room.integrity > 0) return room;
}

export function steer(match: Match, seat: number, dx: unknown, dy: unknown): string {
  if (match.phase === "defense_complete") return "WRONG_PHASE";
  if (typeof dx !== "number" || typeof dy !== "number" || !Number.isFinite(dx) || !Number.isFinite(dy)) {
    return "BAD_INPUT";
  }
  const cx = Math.max(-1, Math.min(1, dx));
  const cy = Math.max(-1, Math.min(1, dy));
  if (seat === HUNTER_SEAT) {
    if (match.bots.includes(HUNTER_SEAT)) return "WRONG_ROLE";
    if (match.phase !== "defense" || !match.hunter) return "WRONG_PHASE";
    match.hunter.vx = cx;
    match.hunter.vy = cy;
    if (Math.hypot(cx, cy) > 0.05) {
      match.hunter.goal = null;
      match.hunter.target = null;
      if (match.hunter.state === "retreating") match.hunter.state = "hunting";
    }
    return "ACCEPTED";
  }
  const defender = match.defenders[seat];
  if (!defender || defender.eliminated) return "WRONG_ROLE";
  defender.vx = cx;
  defender.vy = cy;
  if (Math.hypot(cx, cy) > 0.05) defender.goal = null;
  return "ACCEPTED";
}

export function moveTo(match: Match, seat: number, x: unknown, y: unknown): string {
  if (match.phase === "defense_complete") return "WRONG_PHASE";
  if (typeof x !== "number" || typeof y !== "number" || !Number.isFinite(x) || !Number.isFinite(y)) {
    return "BAD_INPUT";
  }
  const tx = Math.floor(x);
  const ty = Math.floor(y);
  if (tx < 0 || ty < 0 || tx >= W || ty >= H || GRID[ty][tx] === 0) return "INVALID_TILE";
  if (seat === HUNTER_SEAT) {
    if (match.bots.includes(HUNTER_SEAT)) return "WRONG_ROLE";
    if (match.phase !== "defense" || !match.hunter) return "WRONG_PHASE";
    const tag = TILE_TO_ROOM.get(tileKey(tx, ty));
    if (tag && match.rooms[tag.roomId].integrity > 0) {
      return hunt(match, seat, tag.roomId);
    }
    match.hunter.vx = 0;
    match.hunter.vy = 0;
    match.hunter.target = null;
    match.hunter.goal = { x: tx + 0.5, y: ty + 0.5 };
    return "ACCEPTED";
  }
  const defender = match.defenders[seat];
  if (!defender || defender.eliminated) return "WRONG_ROLE";
  const tag = TILE_TO_ROOM.get(tileKey(tx, ty));
  if (tag && match.rooms[tag.roomId].owner === null && defender.roomId === null) {
    return claim(match, seat, tag.roomId);
  }
  if (!canDefenderWalk(match, defender, tx, ty)) {
    if (defender.roomId !== null && defender.insideRoom === defender.roomId) {
      defender.unlatched = true;
    }
    if (!canDefenderWalk(match, defender, tx, ty)) return "BLOCKED";
  }
  defender.vx = 0;
  defender.vy = 0;
  defender.goal = { x: tx + 0.5, y: ty + 0.5 };
  return "ACCEPTED";
}

export function claim(match: Match, seat: number, roomId: number): string {
  if (match.phase === "defense_complete") return "WRONG_PHASE";
  if (!Number.isInteger(roomId) || !match.rooms[roomId]) return "INVALID_ROOM";
  const defender = match.defenders[seat];
  if (!defender || defender.eliminated || seat === HUNTER_SEAT) return "WRONG_ROLE";
  if (defender.roomId !== null && match.rooms[defender.roomId].integrity > 0) return "ALREADY_SETTLED";
  const room = match.rooms[roomId];
  if (room.owner !== null) return "OCCUPIED";
  if (match.phase === "defense" && room.revision > 0 && room.integrity <= 0) return "BREACHED";
  const [ex, ey] = ROOM_META[roomId].entry;
  defender.vx = 0;
  defender.vy = 0;
  defender.goal = { x: ex + 0.5, y: ey + 0.5, claimRoom: roomId };
  return "ACCEPTED";
}

export function toggleUnlatch(match: Match, seat: number, evacuate = false): string {
  if (match.phase !== "defense") return "WRONG_PHASE";
  const defender = match.defenders[seat];
  if (!defender || defender.eliminated) return "WRONG_ROLE";
  const room = activeRoom(match, seat);
  if (!room) return "NOT_OWNER";
  if (evacuate) {
    defender.unlatched = true;
    const [tx, ty] = ROOM_META[room.id].threshold;
    defender.vx = 0;
    defender.vy = 0;
    defender.goal = { x: tx + 0.5, y: ty + 0.5 };
    emit(match, { kind: "evac", x: tx + 0.5, y: ty + 0.5 });
    return "ACCEPTED";
  }
  defender.unlatched = !defender.unlatched;
  return "ACCEPTED";
}

function chooseAutoTile(room: Room, kind: StructureKind): [number, number] | null {
  const occupied = new Set(room.structures.map(s => tileKey(s.x, s.y)));
  const candidates = ROOM_META[room.id].buildList.filter(([x, y]) => !occupied.has(tileKey(x, y)));
  if (candidates.length === 0) return null;
  if (kind === "turret") return candidates[0];
  if (kind === "capacitor") {
    const turrets = room.structures.filter(s => s.kind === "turret");
    if (turrets.length > 0) {
      const adjacent = candidates.find(([cx, cy]) =>
        turrets.some(t => Math.abs(t.x - cx) <= 1 && Math.abs(t.y - cy) <= 1));
      if (adjacent) return adjacent;
    }
    return candidates[Math.min(2, candidates.length - 1)];
  }
  return candidates[candidates.length - 1];
}

export function build(
  match: Match,
  seat: number,
  itemId: unknown,
  revision: unknown,
  tileX?: unknown,
  tileY?: unknown,
): string {
  if (match.phase !== "defense") return "WRONG_PHASE";
  const room = activeRoom(match, seat);
  if (!room) return "NOT_OWNER";
  if (room.revision !== revision) return "STALE_BUILD";
  if (typeof itemId !== "string" || !Object.hasOwn(CATALOG, itemId)) return "INVALID_ITEM";
  const item = CATALOG[itemId as CatalogId];
  const suppliesCost = itemSuppliesCost(room, item.supplies);

  if (item.kind === "shutter") {
    if (room.shutter !== item.requires) return "PREREQUISITE";
    if (room.supplies < suppliesCost || room.charge < item.charge) return "INSUFFICIENT";
    room.supplies -= suppliesCost;
    room.charge -= item.charge;
    room.shutter = item.tier;
    room.integrity += SHUTTER_HP[item.tier] - SHUTTER_HP[item.requires];
    room.revision++;
    syncRoomCounts(room);
    return "ACCEPTED";
  }

  const hasTile = typeof tileX === "number" && typeof tileY === "number" &&
    Number.isInteger(tileX) && Number.isInteger(tileY);

  if (item.requires > 0) {
    let targetStruct = hasTile
      ? room.structures.find(s => s.x === tileX && s.y === tileY && s.kind === item.kind && s.tier === item.requires)
      : room.structures.find(s => s.kind === item.kind && s.tier === item.requires);

    if (!targetStruct && item.kind === "generator" && !hasTile && room.generator === 1) {
      if (room.supplies < suppliesCost || room.charge < item.charge) return "INSUFFICIENT";
      room.supplies -= suppliesCost;
      room.charge -= item.charge;
      room.generator = 2;
      room.revision++;
      syncRoomCounts(room);
      return "ACCEPTED";
    }
    if (!targetStruct) return "PREREQUISITE";
    if (room.supplies < suppliesCost || room.charge < item.charge) return "INSUFFICIENT";
    room.supplies -= suppliesCost;
    room.charge -= item.charge;
    targetStruct.tier = item.tier;
    room.revision++;
    syncRoomCounts(room);
    return "ACCEPTED";
  }

  const existingOfKind = room.structures.filter(s => s.kind === item.kind).length;
  if (existingOfKind >= item.maxCount) return "SLOT_LIMIT";

  let spot: [number, number] | null = null;
  if (hasTile) {
    const tx = tileX as number;
    const ty = tileY as number;
    const meta = ROOM_META[room.id];
    const isEntry = tx === meta.entry[0] && ty === meta.entry[1];
    if (isEntry || !meta.interiorSet.has(tileKey(tx, ty))) return "INVALID_TILE";
    if (room.structures.some(s => s.x === tx && s.y === ty)) return "TILE_OCCUPIED";
    spot = [tx, ty];
  } else {
    spot = chooseAutoTile(room, item.kind as StructureKind);
  }
  if (!spot) return "NO_SPACE";
  if (room.supplies < suppliesCost || room.charge < item.charge) return "INSUFFICIENT";

  room.supplies -= suppliesCost;
  room.charge -= item.charge;
  room.structures.push({
    id: room.nextStructureId++,
    kind: item.kind as StructureKind,
    tier: 1,
    x: spot[0],
    y: spot[1],
    jammedUntil: 0,
  });
  room.revision++;
  syncRoomCounts(room);
  return "ACCEPTED";
}

export function repair(match: Match, seat: number): string {
  if (match.phase !== "defense") return "WRONG_PHASE";
  const room = activeRoom(match, seat);
  if (!room) return "NOT_OWNER";
  const maximum = SHUTTER_HP[room.shutter];
  if (room.integrity >= maximum) return "FULL_INTEGRITY";
  if (match.tick < room.repairReadyTick) return "COOLDOWN";
  if (room.supplies < 6) return "INSUFFICIENT";

  room.supplies -= 6;
  const heal = room.perk === "medbay" ? 24 : 16;
  room.integrity = Math.min(maximum, room.integrity + heal);
  room.repairReadyTick = match.tick + 65;
  return "ACCEPTED";
}

export function transfer(match: Match, seat: number, recipient: unknown = 1 - seat): string {
  if (match.phase !== "defense") return "WRONG_PHASE";
  const sender = activeRoom(match, seat);
  if (!sender) return "NOT_OWNER";
  if (typeof recipient !== "number" || !Number.isInteger(recipient) || recipient === seat) return "INVALID_RECIPIENT";
  const receiver = activeRoom(match, recipient);
  if (!receiver) return "TEAMMATE_UNAVAILABLE";
  if (match.tick < sender.transferReadyTick) return "COOLDOWN";
  if (sender.charge < TRANSFER_AMOUNT) return "INSUFFICIENT";
  if (receiver.charge > receiver.chargeCap - TRANSFER_AMOUNT) return "CAPACITY";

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
  const [dx, dy] = ROOM_META[room.id].door;
  const dist = Math.hypot(hunter.x - (dx + 0.5), hunter.y - (dy + 0.5));
  if (dist > 3.6 || hunter.state === "recovering") return "HUNTER_OUT_OF_RANGE";
  if (match.tick < hunter.stunnedUntil) return "ALREADY_STUNNED";
  const cost = empChargeCost(room);
  if (room.charge < cost) return "INSUFFICIENT";

  room.charge -= cost;
  room.empReadyTick = match.tick + EMP_COOLDOWN;
  hunter.stunnedUntil = match.tick + EMP_DURATION + 1;
  emit(match, { kind: "emp", x: dx + 0.5, y: dy + 0.5, tx: hunter.x, ty: hunter.y });
  return "ACCEPTED";
}

export function hunt(match: Match, seat: number, roomId: unknown): string {
  if (seat !== HUNTER_SEAT || match.bots.includes(seat)) return "WRONG_ROLE";
  if (match.phase !== "defense") return "WRONG_PHASE";
  if (typeof roomId !== "number" || !Number.isInteger(roomId) || !match.rooms[roomId]) return "INVALID_ROOM";
  const room = match.rooms[roomId];
  if (room.owner === null && room.integrity === 0) return "INVALID_ROOM";
  const hunter = match.hunter!;
  hunter.vx = 0;
  hunter.vy = 0;
  hunter.target = roomId;
  const [tx, ty] = ROOM_META[roomId].threshold;
  hunter.goal = { x: tx + 0.5, y: ty + 0.5 };
  if (hunter.state === "retreating") hunter.state = "hunting";
  return "ACCEPTED";
}

export function hunterSkill(match: Match, seat: number, skill: unknown): string {
  if (match.phase !== "defense" || !match.hunter) return "WRONG_PHASE";
  if (seat !== HUNTER_SEAT) return "WRONG_ROLE";
  const hunter = match.hunter;
  if (match.tick < hunter.stunnedUntil || hunter.state === "recovering") return "STUNNED";
  if (skill === "lunge") {
    if (match.tick < hunter.lungeReadyTick) return "COOLDOWN";
    hunter.lungeUntil = match.tick + 25;
    hunter.lungeReadyTick = match.tick + 100;
    noteRadarActivity(match);
    return "ACCEPTED";
  }
  if (skill === "roar") {
    if (hunter.level < 2) return "LOCKED";
    if (match.tick < hunter.roarReadyTick) return "COOLDOWN";
    hunter.roarUntil = match.tick + 12;
    hunter.roarReadyTick = match.tick + 180;
    for (const room of match.rooms) {
      for (const s of room.structures) {
        if (s.kind === "turret" && Math.hypot(s.x + 0.5 - hunter.x, s.y + 0.5 - hunter.y) <= 6.5) {
          s.jammedUntil = Math.max(s.jammedUntil, match.tick + 32);
        }
      }
    }
    emit(match, { kind: "roar", x: hunter.x, y: hunter.y });
    noteRadarActivity(match);
    return "ACCEPTED";
  }
  if (skill === "blackout") {
    if (hunter.level < 3) return "LOCKED";
    if (match.tick < hunter.blackoutReadyTick) return "COOLDOWN";
    hunter.blackoutReadyTick = match.tick + 260;
    match.breaker.trippedUntil = Math.max(match.breaker.trippedUntil, match.tick + 140);
    emit(match, { kind: "blackout", x: match.breaker.x, y: match.breaker.y });
    noteRadarActivity(match);
    return "ACCEPTED";
  }
  return "INVALID_SKILL";
}

function noteRadarActivity(match: Match) {
  const radioRoom = match.rooms[1];
  if (radioRoom && radioRoom.owner !== null && radioRoom.integrity > 0) {
    match.radarUntil = Math.max(match.radarUntil, match.tick + 35);
  }
}

function awardHunterXp(hunter: Hunter, amount: number) {
  hunter.xp += amount;
  while (hunter.level < 4 && hunter.xp >= HUNTER_LEVEL_XP[hunter.level]) {
    hunter.level++;
    const bonus = HUNTER_LEVEL_HP[hunter.level] - hunter.maxHp;
    hunter.maxHp = HUNTER_LEVEL_HP[hunter.level];
    hunter.hp = Math.min(hunter.maxHp, hunter.hp + bonus + 20);
  }
}

function advanceDefenderBot(match: Match, defender: Defender) {
  if (defender.eliminated) return;
  const { seat } = defender;
  if (match.phase === "setup") {
    if (match.tick < 20 || defender.roomId !== null) return;
    if (defender.goal?.claimRoom != null && match.rooms[defender.goal.claimRoom].owner === null) return;
    const taken = new Set(match.defenders.map(d => d.goal?.claimRoom).filter(v => v != null));
    const open = match.rooms.find(r => r.owner === null && !taken.has(r.id))
      ?? match.rooms.find(r => r.owner === null);
    if (open) claim(match, seat, open.id);
    return;
  }

  const room = activeRoom(match, seat);
  if (!room) {
    const open = match.rooms.find(r => r.owner === null && r.revision === 0);
    if (open && defender.goal?.claimRoom !== open.id) claim(match, seat, open.id);
    return;
  }

  if (room.integrity <= room.maxIntegrity - 16 && repair(match, seat) === "ACCEPTED") return;
  if (room.integrity <= 34 && emp(match, seat) === "ACCEPTED") return;

  const priorities: CatalogId[] = [
    "turret_1",
    "generator_1",
    "shutter_2",
    "capacitor_1",
    "turret_2",
    "drone_1",
    "generator_2",
    "shutter_3",
  ];
  for (const id of priorities) {
    if (build(match, seat, id, room.revision) === "ACCEPTED") return;
  }

  const teammate = match.rooms.find(c =>
    c.owner !== null && c.owner !== seat && c.integrity > 0 && c.charge < 8);
  if (room.charge >= 18 && teammate) transfer(match, seat, teammate.owner!);
}

function updateDefenderMovement(match: Match) {
  const arrivals: Array<{ defender: Defender; roomId: number }> = [];
  for (const defender of match.defenders) {
    if (defender.eliminated) continue;
    let dx = defender.vx;
    let dy = defender.vy;
    if (Math.hypot(dx, dy) <= 0.05 && defender.goal) {
      const dist = Math.hypot(defender.goal.x - defender.x, defender.goal.y - defender.y);
      if (dist <= 0.35) {
        defender.x = defender.goal.x;
        defender.y = defender.goal.y;
        defender.goal = null;
        dx = 0;
        dy = 0;
      } else {
        const next = bfsNextCenter(defender.x, defender.y, defender.goal.x, defender.goal.y,
          (tx, ty) => canDefenderWalk(match, defender, tx, ty));
        if (next) {
          dx = next[0] - defender.x;
          dy = next[1] - defender.y;
        } else {
          defender.goal = null;
        }
      }
    }
    if (Math.hypot(dx, dy) > 0.02) {
      const len = Math.hypot(dx, dy);
      defender.fx = dx / len;
      defender.fy = dy / len;
      const [nx, ny] = slideMove(defender.x, defender.y, dx, dy, 0.44,
        (tx, ty) => canDefenderWalk(match, defender, tx, ty));
      defender.x = nx;
      defender.y = ny;
    }

    const curKey = tileKey(Math.floor(defender.x), Math.floor(defender.y));
    const tag = TILE_TO_ROOM.get(curKey);
    defender.insideRoom = tag && !tag.isDoor && match.rooms[tag.roomId].integrity > 0 ? tag.roomId : null;

    if (tag && !tag.isDoor) {
      const room = match.rooms[tag.roomId];
      const canClaim = room.owner === null && room.revision === 0 &&
        (defender.roomId === null || match.rooms[defender.roomId].integrity <= 0);
      if (canClaim) arrivals.push({ defender, roomId: room.id });
    }
    if (defender.goal?.claimRoom != null && match.rooms[defender.goal.claimRoom].owner !== null) {
      if (match.phase === "setup") {
        defender.goal = { x: 21.5, y: 38.5 };
      } else {
        defender.goal = null;
      }
    }
  }

  const count = Math.max(1, match.defenders.length);
  const first = (match.seed + match.tick) % count;
  arrivals.sort((a, b) => ((a.defender.seat - first + count) % count) - ((b.defender.seat - first + count) % count));
  for (const { defender, roomId } of arrivals) {
    const room = match.rooms[roomId];
    if (room.owner === null) settle(match, defender, room);
    else if (match.phase === "setup") defender.goal = { x: 21.5, y: 38.5 };
  }
}

function updateObjectives(match: Match) {
  if (match.tick === 1100 || match.tick === 2100) {
    match.breaker.trippedUntil = Math.max(match.breaker.trippedUntil, match.tick + 180);
    emit(match, { kind: "blackout", x: match.breaker.x, y: match.breaker.y });
  }
  if (match.tick >= 420 && (match.tick - 420) % 260 === 0 && match.crates.length < 2) {
    const free = CRATE_SPOTS.filter(([sx, sy]) =>
      !match.crates.some(c => Math.hypot(c.x - sx, c.y - sy) < 1));
    if (free.length > 0) {
      const pick = free[(match.seed + Math.floor(match.tick / 260)) % free.length];
      match.crates.push({ id: match.nextCrateId++, x: pick[0], y: pick[1] });
    }
  }

  for (const defender of match.defenders) {
    if (defender.eliminated) continue;
    if (match.tick < match.breaker.trippedUntil &&
        Math.hypot(defender.x - match.breaker.x, defender.y - match.breaker.y) <= 1.6) {
      match.breaker.trippedUntil = 0;
      creditReward(match, defender, 18, 10);
      emit(match, { kind: "breaker_fixed", x: match.breaker.x, y: match.breaker.y });
    }
    for (let i = match.crates.length - 1; i >= 0; i--) {
      const crate = match.crates[i];
      if (Math.hypot(defender.x - crate.x, defender.y - crate.y) <= 1.35) {
        match.crates.splice(i, 1);
        creditReward(match, defender, 22, 8);
        emit(match, { kind: "crate", x: crate.x, y: crate.y });
      }
    }
  }
}

function creditReward(match: Match, defender: Defender, supplies: number, charge: number) {
  const room = activeRoom(match, defender.seat);
  if (room) {
    room.supplies = Math.min(200, room.supplies + supplies);
    room.charge = Math.min(room.chargeCap, room.charge + charge);
  } else {
    defender.carrySupplies += supplies;
    defender.carryCharge += charge;
  }
}

function advanceHunter(match: Match, hunter: Hunter) {
  const tick = match.tick;
  if (tick < hunter.stunnedUntil) return;

  const isBot = match.bots.includes(HUNTER_SEAT);

  if (hunter.state === "retreating") {
    if (Math.hypot(hunter.x - 21.5, hunter.y - 1.5) > 1.0) {
      hunter.goal = { x: 21.5, y: 1.5 };
    } else {
      hunter.state = "recovering";
      hunter.recoveryTick = tick + 30;
      hunter.goal = null;
    }
  }
  if (hunter.state === "recovering") {
    if (tick < hunter.recoveryTick) return;
    hunter.hp = Math.min(hunter.maxHp, hunter.hp + 75);
    hunter.state = "hunting";
  }

  if (!isBot && hunter.y <= 3.0 && hunter.hp < hunter.maxHp && tick % 10 === 0) {
    hunter.hp = Math.min(hunter.maxHp, hunter.hp + 18);
  }

  let chaseDefender: Defender | null = null;
  if (isBot && hunter.state === "hunting") {
    for (const def of match.defenders) {
      if (def.eliminated || def.insideRoom !== null) continue;
      const d = Math.hypot(def.x - hunter.x, def.y - hunter.y);
      if (d <= 9.5 && (!chaseDefender || d < Math.hypot(chaseDefender.x - hunter.x, chaseDefender.y - hunter.y))) {
        chaseDefender = def;
      }
    }

    if (chaseDefender) {
      hunter.goal = { x: chaseDefender.x, y: chaseDefender.y };
      if (Math.hypot(chaseDefender.x - hunter.x, chaseDefender.y - hunter.y) > 2.5) {
        hunterSkill(match, HUNTER_SEAT, "lunge");
      }
    } else if (hunter.target === null || match.rooms[hunter.target].integrity <= 0 || tick >= hunter.nextReview) {
      let best = -Infinity;
      hunter.target = null;
      for (const room of match.rooms) {
        if (room.owner === null || room.integrity <= 0) continue;
        const [tx, ty] = ROOM_META[room.id].threshold;
        const dist = Math.hypot(tx + 0.5 - hunter.x, ty + 0.5 - hunter.y);
        const lowBonus = room.integrity * 2 <= room.maxIntegrity ? 6 : 0;
        const score = 28 - dist + lowBonus - 2.5 * room.structures.filter(s => s.kind === "turret").length;
        if (score > best) {
          best = score;
          hunter.target = room.id;
        }
      }
      if (hunter.target !== null) {
        const [tx, ty] = ROOM_META[hunter.target].threshold;
        hunter.goal = { x: tx + 0.5, y: ty + 0.5 };
      }
      hunter.nextReview = tick + 50;
    } else if (hunter.target !== null && !hunter.goal) {
      const [tx, ty] = ROOM_META[hunter.target].threshold;
      hunter.goal = { x: tx + 0.5, y: ty + 0.5 };
    }

    if (hunter.level >= 3 && tick >= hunter.blackoutReadyTick && tick >= match.breaker.trippedUntil) {
      hunterSkill(match, HUNTER_SEAT, "blackout");
    }
    if (hunter.level >= 2 && tick >= hunter.roarReadyTick) {
      const nearbyTurrets = match.rooms.reduce((sum, r) =>
        sum + (r.integrity > 0 ? r.structures.filter(s =>
          s.kind === "turret" && Math.hypot(s.x + 0.5 - hunter.x, s.y + 0.5 - hunter.y) <= 6.2).length : 0), 0);
      if (nearbyTurrets >= 1) hunterSkill(match, HUNTER_SEAT, "roar");
    }
    if (hunter.goal && Math.hypot(hunter.goal.x - hunter.x, hunter.goal.y - hunter.y) > 5.0) {
      hunterSkill(match, HUNTER_SEAT, "lunge");
    }
  }

  let dx = hunter.vx;
  let dy = hunter.vy;
  if (Math.hypot(dx, dy) <= 0.05 && hunter.goal) {
    const dist = Math.hypot(hunter.goal.x - hunter.x, hunter.goal.y - hunter.y);
    if (dist <= 0.32) {
      hunter.x = hunter.goal.x;
      hunter.y = hunter.goal.y;
      hunter.goal = null;
      dx = 0;
      dy = 0;
    } else {
      const next = bfsNextCenter(hunter.x, hunter.y, hunter.goal.x, hunter.goal.y,
        (tx, ty) => canHunterWalk(match, tx, ty));
      if (next) {
        dx = next[0] - hunter.x;
        dy = next[1] - hunter.y;
      } else {
        hunter.goal = null;
      }
    }
  }

  if (Math.hypot(dx, dy) > 0.02) {
    const len = Math.hypot(dx, dy);
    hunter.fx = dx / len;
    hunter.fy = dy / len;
    let speed = tick < hunter.lungeUntil ? 0.76 : 0.5;
    const laundry = match.rooms[0];
    if (laundry.owner !== null && laundry.integrity > 0) {
      const [lx, ly] = ROOM_META[0].door;
      if (Math.hypot(hunter.x - (lx + 0.5), hunter.y - (ly + 0.5)) <= 3.0) speed *= 0.78;
    }
    const [nx, ny] = slideMove(hunter.x, hunter.y, dx, dy, speed,
      (tx, ty) => canHunterWalk(match, tx, ty));
    hunter.x = nx;
    hunter.y = ny;
  }

  if (hunter.state === "hunting" && tick >= hunter.attackReadyTick) {
    const exposed = match.defenders.find(d =>
      !d.eliminated && d.insideRoom === null && Math.hypot(d.x - hunter.x, d.y - hunter.y) <= 1.45);
    if (exposed) {
      exposed.hp = Math.max(0, exposed.hp - 38);
      hunter.attackReadyTick = tick + 10;
      awardHunterXp(hunter, 24);
      noteRadarActivity(match);
      emit(match, { kind: "body_hit", x: exposed.x, y: exposed.y, value: 38 });
      if (exposed.hp === 0) exposed.eliminated = true;
    }
  }
}

function turretDamage(room: Room, turret: Structure): { dmg: number; supercharged: boolean } {
  const base = turret.tier >= 2 ? 7 : 4;
  const supercharged = room.structures.some(s =>
    s.kind === "capacitor" && Math.abs(s.x - turret.x) <= 1 && Math.abs(s.y - turret.y) <= 1);
  return { dmg: base + (supercharged ? 2 : 0), supercharged };
}

function defensePulse(match: Match, hunter: Hunter) {
  const blackout = match.tick < match.breaker.trippedUntil;

  for (const room of match.rooms) {
    if (room.owner === null || room.integrity <= 0) continue;
    const owner = match.defenders[room.owner];
    if (!owner || owner.eliminated) continue;

    let supplyGain = (room.generator >= 2 ? 3 : 2) + (room.perk === "cache" ? 1 : 0);
    let chargeGain = (room.generator >= 2 ? 2 : 1) + (room.perk === "turbine" ? 1 : 0);
    for (const s of room.structures) {
      if (s.kind === "generator") {
        supplyGain += s.tier >= 2 ? 2 : 1;
        chargeGain += s.tier >= 2 ? 2 : 1;
      }
    }
    if (blackout) chargeGain = Math.max(1, Math.floor(chargeGain * 0.5));

    room.supplies = Math.min(200, room.supplies + supplyGain);
    room.charge = Math.min(room.chargeCap, room.charge + chargeGain);

    if (room.drone > 0) {
      if (room.integrity < room.maxIntegrity && room.supplies >= 1) {
        room.supplies -= 1;
        room.integrity = Math.min(room.maxIntegrity, room.integrity + 4);
      }
      for (const def of match.defenders) {
        if (!def.eliminated && def.insideRoom === room.id && def.hp < 100) {
          def.hp = Math.min(100, def.hp + 10);
        }
      }
    }
    if (room.perk === "medbay") {
      for (const def of match.defenders) {
        if (!def.eliminated && def.insideRoom === room.id && def.hp < 100) {
          def.hp = Math.min(100, def.hp + 15);
        }
      }
    }
  }

  for (const room of match.rooms) {
    if (room.owner === null || room.integrity <= 0 || hunter.hp <= 0) continue;
    for (const s of room.structures) {
      if (s.kind !== "turret" || match.tick < s.jammedUntil || room.charge <= 0 || hunter.hp <= 0) continue;
      const range = s.tier >= 2 ? 9.5 : 7.5;
      const sx = s.x + 0.5;
      const sy = s.y + 0.5;
      if (Math.hypot(hunter.x - sx, hunter.y - sy) <= range) {
        room.charge--;
        const { dmg, supercharged } = turretDamage(room, s);
        hunter.hp = Math.max(0, hunter.hp - dmg);
        emit(match, { kind: "shot", x: sx, y: sy, tx: hunter.x, ty: hunter.y, value: dmg, supercharged });
      }
    }
  }

  if (hunter.hp === 0 || hunter.state !== "hunting") return;
  if (match.bots.includes(HUNTER_SEAT) && hunter.hp <= Math.floor(hunter.maxHp * 0.25) && hunter.retreats < 2) {
    hunter.state = "retreating";
    hunter.retreats++;
    hunter.target = null;
    hunter.goal = { x: 21.5, y: 1.5 };
    return;
  }
  if (match.tick < hunter.stunnedUntil || match.tick < hunter.attackReadyTick) return;

  let doorRoom: Room | null = null;
  if (hunter.target !== null && match.rooms[hunter.target]?.integrity > 0) {
    const [dx, dy] = ROOM_META[hunter.target].door;
    if (Math.hypot(hunter.x - (dx + 0.5), hunter.y - (dy + 0.5)) <= 2.1) {
      doorRoom = match.rooms[hunter.target];
    }
  }
  if (!doorRoom) {
    for (const candidate of match.rooms) {
      if (candidate.owner === null || candidate.integrity <= 0) continue;
      const [dx, dy] = ROOM_META[candidate.id].door;
      if (Math.hypot(hunter.x - (dx + 0.5), hunter.y - (dy + 0.5)) <= 1.85) {
        doorRoom = candidate;
        break;
      }
    }
  }
  if (!doorRoom) return;

  const lateBonus = match.tick >= 2600 ? 4 : match.tick >= 1400 ? 2 : 0;
  const erosion = HUNTER_LEVEL_DMG[hunter.level] + lateBonus;
  doorRoom.integrity = Math.max(0, doorRoom.integrity - erosion);
  hunter.attackReadyTick = match.tick + 10;
  const [dx, dy] = ROOM_META[doorRoom.id].door;
  emit(match, { kind: "slash", x: dx + 0.5, y: dy + 0.5, value: erosion });
  noteRadarActivity(match);

  if (doorRoom.integrity === 0) {
    awardHunterXp(hunter, 45);
    emit(match, { kind: "breach", x: dx + 0.5, y: dy + 0.5 });
    for (const def of match.defenders) {
      if (!def.eliminated && def.insideRoom === doorRoom.id) {
        def.insideRoom = null;
        def.hp = 0;
        def.eliminated = true;
      }
    }
    if (hunter.target === doorRoom.id) hunter.target = null;
  } else {
    awardHunterXp(hunter, 8);
  }
}

export function advance(match: Match) {
  if (match.phase === "defense_complete") return;
  match.tick++;
  match.events = match.events.filter(e => match.tick - e.tick <= 3);

  if (match.tick % 10 === 0) {
    for (const defender of match.defenders) {
      if (match.bots.includes(defender.seat)) advanceDefenderBot(match, defender);
    }
  }

  updateDefenderMovement(match);

  if (match.phase === "defense") {
    const hunter = match.hunter!;
    updateObjectives(match);
    advanceHunter(match, hunter);
    if ((match.tick - SETUP_END) % 10 === 0) defensePulse(match, hunter);

    const allDefendersEliminated = match.defenders.every(d => d.eliminated);

    if (hunter.hp === 0) match.result = "hunter_defeated";
    else if (allDefendersEliminated) match.result = "defenders_lost";
    else if (match.tick === DEFENSE_END) match.result = "extracted";
    if (match.result) match.phase = "defense_complete";
    return;
  }

  if (match.tick === SETUP_END) {
    for (const defender of match.defenders) {
      if (defender.roomId === null && !defender.eliminated) {
        const open = match.rooms.find(room => room.owner === null);
        if (open) {
          const [ex, ey] = ROOM_META[open.id].entry;
          defender.x = ex + 0.5;
          defender.y = ey + 0.5;
          settle(match, defender, open);
        }
      }
    }
    match.phase = "defense";
    match.hunter = {
      x: 21.5,
      y: 1.5,
      vx: 0,
      vy: 0,
      fx: 0,
      fy: 1,
      hp: HUNTER_LEVEL_HP[1],
      maxHp: HUNTER_LEVEL_HP[1],
      xp: 0,
      level: 1,
      state: "hunting",
      target: null,
      goal: null,
      nextReview: 0,
      retreats: 0,
      recoveryTick: 0,
      stunnedUntil: 0,
      attackReadyTick: 0,
      lungeUntil: 0,
      lungeReadyTick: 0,
      roarUntil: 0,
      roarReadyTick: 0,
      blackoutReadyTick: 0,
    };
  }
}
