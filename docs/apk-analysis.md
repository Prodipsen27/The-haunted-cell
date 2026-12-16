# Haunted Dorm 1.8.6 | Static analysis

**The matching screen can fill seats locally.** The JavaScript schedules a callback, chooses portraits and cosmetics on the device, appends records to a local array, and can transition to play. Separate routines create simulated players, choose rooms and plan purchases. An animated roster is consequently a poor test of live multiplayer. The strongest positive evidence for possible online play is a routine that accepts a batch of room balances, alongside socket URL settings. The available files do not establish a live path between those two findings.

For implementation, start with [the multiplayer design](multiplayer-design.md). Its first acceptance test requires two independently connected clients to disagree over the same room and converge on one owner. This is a stronger test than displaying two names.

## What was inspected

| Property | Observation |
|---|---|
| Input | [haunteddorm.apk](../haunteddorm.apk), 83,674,952 bytes, 1,394 ZIP entries |
| APK SHA-256 | `5854b7896db7d3114714646add83b793ad9091b5527571ec25a8a44e0a15af98` |
| Manifest | `com.haunteddorm.mihuan`, version name `1.8.6`, code `186`, min SDK 24, target and compile SDK 36 |
| Launch | Application `com.safedk.android.SafeDKApplication`, exported launcher `demo.MainActivity`, orientation 1 (portrait) |
| Packaging | Eight top-level DEX files, an additional DEX under `assets/audience_network/`, zero entries under `lib/` |
| Split requirement | Manifest `requiredSplitTypes` is `base__abi,base__density`. Only the base APK was present. A device run would need the matching split set. |
| Signing records | REA found one v2 and one v3 signer record with the same declared certificate digest. Content digests were self-consistent. Signature authenticity was unverified. |
| Certificate SHA-256 | `1d70382b835ec8cc28bfaa615cc3eac931ccccf70580b227e149d550314326a3` |
| Integrity check | Python ZIP CRC validation succeeded for every member. Independent SHA-256 agreed with REA. |

**Evidence conventions.** File paths beginning with `/` below are logical names in the Laya cache. Other paths are actual APK members. Bundle positions are zero-based Unicode character offsets in the UTF-8 decoded `/js/bundle.js`, before formatting. Searching the adjacent identifier is simpler than going to a line number because the file has no line breaks. Positions refer only to this hash.

### REA coverage and independent checks

| Investigation | Result |
|---|---|
| REA `inspect_apk_signature` | Parent evidence `ev_ccc1eec2feda9035a1590e1533a039a7b391b9c89e82459538dbea47d9c846ac`. Four signing bytes outside recognized fields went uninterpreted. |
| REA `analyze_javascript_application` | Parent evidence `ev_9c3e1c0ba84cc38cd39047e2e8f2f2596ff96c3d15319cd51c535b0495fd8e18`. Selected the game index, runtime index and runtime config from a temporary directory of 14 scripts. All three parsed, 17,750 bytes and 2,204 syntax nodes. Semantic coverage was partial. |
| REA broader pass | Partial evidence `ev_32c8dfe52976dd5632c2b5e86ddcf77bff7c077b59ffc4d3f9f8b0b63f353ed7`. Five of six selected scripts parsed. The full obfuscated bundle reached the 300-second per-source deadline. |
| REA focused pass | Parent evidence `ev_09c8c9282021e5d6d4c56c130ffc0d3b7c0db00a67ca0222fe62fa944bfaa38e`. Parsed seven method bodies in temporary class wrappers, 4,047 syntax nodes and zero parse failures. These were `MatchEvent`, `CreateAllPlayer`, `FindRoom`, `GoldCoinDetection`, `SearchRoom`, `BloodVolumeDetector` and `SetOthersEconomic`. Isolating methods leaves references to enclosing code unresolved. |
| Android inspection | REA's JADX bridge was unconfigured and Apktool was missing. Read the binary XML string pool and start-element attributes directly. Cross-checked the launcher against DEX class definitions and method references. |
| Game inspection | Matched the cache index, parsed JSON, tallied schema variants and examined readable control flow in the obfuscated JavaScript. Method observations below come from direct inspection. Dynamic property resolution, encoded strings and native callbacks limit reachability claims. |

The APK was read as data. There was no installation, gameplay session, network capture, account access or contact with a game service. Static inspection can establish the presence and behavior of individual code paths. It cannot identify which remote configuration or mode a particular player receives today.

## 1. From Android to a playable scene

```mermaid
flowchart TD
    A["Android launcher · demo.MainActivity"] --> B["initEngine · Laya GameEngine and runtime proxy"]
    B --> C["Runtime bootstrap · assets/scripts/index.js"]
    C --> D["AppCache · stand.alone.version"]
    D --> E["Game bootstrap · /index.js"]
    E --> F["Laya core → animation → UI"]
    F --> G["/js/bundle.js · game logic"]
    G --> H["JSON scenes, prefabs and configuration"]
    G --> I["Simulation, timers and event handlers"]
    I --> J["Local storage and platform bridge"]
```

1. In `classes6.dex`, the launcher extends Android Activity. References in `initEngine` include GameEngine construction, attaching a runtime proxy, setting plugin options, the standalone index URL, plugin initialization and retrieving the view. Pause, resume and destruction methods reference the corresponding plugin hooks. The DEX inspection identified references within methods, without reconstructing every branch.
2. `assets/app.json` names `scripts/index.js` as the runtime entry. Its `loadApp` function around lines 161–183 recognizes the standalone URL, constructs an AppCache and initializes the font path. The same file includes an update branch. Around lines 275–293 it can load cached JavaScript and evaluate it.
3. The second index, logical `/index.js`, sets portrait orientation and requests core, animation, UI and the game bundle in that order. The cached HTML alternate entry contains a landscape meta tag. Both the Android launcher and game index point to portrait.
4. Core assigns version `2.13.0`. Other version strings have different scopes. Runtime app metadata says `1.0.1`, gameConfig says `2.2.6` and the separate data config says `4.4.3`. Use the manifest to identify this Android build.
5. The bundle ends by constructing its main class. Scene JSON references scripts by TypeScript-style paths, including `Script/UpDataScript.ts`. Such references identify components. The 526-entry cache index contains zero TypeScript source files.

### Cache identity and layout

Under `assets/cache/stand.alone.version/` there are 526 payloads and five bookkeeping files. For every path in `allfiles.txt`, the eight lowercase hexadecimal digits of CRC32 over the UTF-8 path **including its initial slash** matched a distinct payload name. All 526 keys also appear in the first column of `filetable1.txt`. This checks the name mapping. ZIP CRC validates the member bytes independently.

| Logical asset | Cache key | Significance |
|---|---|---|
| `/index.js` | `a79d20b7` | 168-byte game loader |
| `/libs/min/laya.core.min.js` | `8fa3770f` | Engine core |
| `/libs/min/laya.ani.min.js` | `dcaf01b3` | Animation support |
| `/libs/min/laya.ui.min.js` | `6d5c1452` | UI support |
| `/js/bundle.js` | `6ab7299a` | 2,970,588 bytes, SHA-256 `1a6b5e642a5b16c4b3ae8ddea98c620178f4f68ab4c8fab8d18c13d03452dc38` |
| `/gameAssets/asset/Main.json` | `2310a679` | Scene declaration |
| `/gameAssets/asset/data/mapsData.json` | `b16e6437` | Grid data |
| `/gameAssets/asset/config/netConfig.json` | `77ca0958` | Four socket URL fields |
| `/Languages/English.json` | `4dbb4c45` | Text and nested display data |

| Extension | JSON | PNG | Atlas | WAV | SK | ANI | JS | TTF | HTML | JPG |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Indexed count | 204 | 155 | 64 | 36 | 34 | 20 | 10 | 1 | 1 | 1 |

Five of the ten cached scripts are short package-loading log statements. The other five are the index, three libraries and bundle. The Android runtime's nine scripts under `assets/scripts/` are outside this count.

## 2. What happens when a match starts

| Bundle position or file | Direct observation | Consequence |
|---|---|---|
| `MatchingUI.json` · `eb9fdf1d` | Named portrait children extend through `head13`. There are alternate groups and mode controls. | A count of image nodes cannot establish a session capacity. |
| 1,645,325 | A repeating Laya timer invokes `MatchEvent`. One mode uses 500 ms. Another branch selects 10 or 1,000 ms based on a GM flag. | The screen has its own clock. These are UI intervals, unsuitable for inferring network tick rate. |
| 1,651,220 · `MatchEvent` | Increments elapsed time, makes a local random draw and, on a draw below 0.7, chooses a pending portrait, removes its index and assigns display data. One branch assigns a pursuer name. Another appends a name, index and skin to `playerArr`. | This path can fill a roster without a peer joining. |
| 1,652,738 · `StartBtnClick` | Checks a local match flag, changes button state and can clear the timer and start play or show an intermediate panel. | Button state and visual completion are distinct. |
| 1,943,859 · `CreateAllPlayer` | Loops over a supplied count, creates players and designates a local player in several mode branches. | Actor allocation and human connection count are different quantities. |
| 2,676,394 · `FindRoom` | Builds a candidate list, removes random choices, queries doors and beds and assigns targets to AI actors. | Bots have explicit navigation goals. |
| 2,679,721 · `GoldCoinDetection` | Skips dead and unsettled AI, reads room resources and examines a pending build or upgrade. | Bots make economic decisions as well as moving. |

The mode comparisons include `Normal`, `Troll`, `Plot`, `Couple`, `Puppet`, `Nightmare`, `CanotDie`, `FireOn`, `NewHunter`, `FightingAngel` and `HoneyBadgerRun`. Some change input handling, roster presentation or death checks. Their presence alone says little about unlock state or availability in a particular region.

### Network evidence, ranked by what it establishes

* **Direct game-state operation.** At 1,255,942, `SetOthersEconomic` reads `data.actors` and applies each record's room ID, gold and flash values to current balances, counters and a separate room record. Only one literal occurrence of the method name was found, at its definition. An encoded call or event binding could still reach it. A batch import is compatible with synchronization, saved data or test scaffolding.
* **Configuration and persistence.** The socket table contains three `ws` values and one `wss` value. A profile initializes an online-mode flag to false near 1,965,229. Its setter near 1,983,267 persists the change. There is also an unlock-count field. These findings establish configuration and storage, with activation unresolved.
* **General connectivity.** The manifest declares Internet permission. Visible HTTP request objects occur near 1,310,320, 1,366,590 and 1,372,764. Platform login, ad callbacks and notice retrieval provide reasons for connectivity independent of a match.
* **Unresolved transport.** A literal search in the game bundle found zero plain `WebSocket` strings. Obfuscation, library wrappers and native code make this a weak negative result. A server accepting movement, arbitrating simultaneous purchases or resuming a seat was never observed.

**Practical conclusion.** Treat the current evidence as proof of a local simulation path. An existing interoperable multiplayer backend remains unverified. The companion design assumes a new service and protocol.

## 3. Simulation and game-state boundaries

The game uses shared managers and event dispatch heavily. Literal counts include 226 `.AddListEvent(` registrations, 796 `.Fire(` calls and 494 `.FireReturn(` calls. These are textual occurrences, including multiple modes. A synchronous query such as a room lookup must be answered from the current simulation state. Turning every event into a remote request would split a single decision across several network round trips.

### Grid, movement and occupancy

* `mapsData.json` holds 25 rectangular arrays totaling 41,907 cells. Outer × inner sizes and counts are 43×37 (2), 43×36 (8), 30×30 (1), 50×50 (1), 41×41 (11), 51×51 (1) and 43×43 (1). The two rectangular formats expose axis transposition bugs that square fixtures can hide.
* Near 1,415,700, map conversion splits each cell into terrain index, terrain rotation, interior index and interior rotation. The four positions have 9, 4, 3 and 4 distinct observed values. The parser converts them to integers. An index's meaning depends on its lookup table.
* `readMap` at 1,414,537 checks bounds and has a special override for changed positions. Near 1,416,442, conversion invokes room discovery. `SearchRoom` at 1,417,421 tracks visited and excluded positions, examines terrain and contents and explores four orthogonal neighbors. Room discovery alone does not establish all movement rules.
* `SelectMap` at 2,656,868 associates map data with a grid. Around 2,658,250 a pathfinder receives that grid. Near 2,659,930 there are map-to-data coordinate conversions and separate walkability updates. A network command should identify a logical tile independent of camera position.
* `goBed` at 1,813,236 cancels a possible sell animation, sets a return state and requests a path via the door position. The adjacent indoor predicate groups several states. Choosing a destination, arriving and activating production are distinct transitions.

### Construction and resources

| Evidence | Reading | Multiplayer design implication |
|---|---|---|
| `GetBuildData` at 1,238,774 | Queries map and plot indexes and branches on mode. | Pin the rules and map together at match start. |
| `GetRoomIGL` and `SetRoomRecordPR` near 1,255,333 | Room-indexed structures contain two balances and two counters. | Define spendable balances separately from cumulative statistics. |
| English entries `BuildData_bed2`, `BuildData_game2` and affordability hints | Two distinct production sources, gold and lightning, with upgrade-dependent output. | Credit income on a common clock. Text gives intended behavior, while executable formulas remain only partly resolved. |
| `GetRoomAllBlock` at 2,060,457 | Filters used blocks by room index. | Validate both ownership and occupancy before spending. |
| Around 2,554,860 | An upgrade path fires a map event and invokes a block upgrade. A mode-specific loop also touches other rooms. | Commit a complete logical change before broadcasting visual effects. |
| `AddRoomBuild` at 2,567,757 and `SetRoomDie` at 2,569,050 | Registers room buildings with a duplicate guard and tracks room death. | Make teardown idempotent and cancel pending production on loss. |

### Pursuit, defense and endings

At 1,545,658, a health check can trigger escape. The neighboring patrol routine queries candidate rooms and door state. The same region contains movement planning, escape, attack initiation and hit handling at 1,548,123, 1,549,444, 1,553,206 and 1,555,174. Other implementations of similarly named methods occur elsewhere, including an empty movement method. A universal state machine for every mode would overstate this evidence.

The English data describes periodic door repair, attack slowdowns, low-health triggers and defenses that react to retreat. A repair handler near 1,860,662 checks that its object is active. A build hit handler near 2,018,292 checks invulnerability. That combination makes the order of incoming damage, protection, repairs and destruction a necessary multiplayer rule. The full original ordering is unresolved.

At 1,948,326, `isAllPlayerDead` inspects the player collection. Calls around 1,743,942–1,744,300 occur in mode-specific branches. Local outcome events have multiple producers. The result screen has separate win and loss groups, reward controls and a close action. A client closing this screen should have no effect on the outcome stored by a new match service.

## 4. Configuration and interface audit

The following keys are relative to `/gameAssets/asset/` unless they start with a slash. They describe the packaged tables. Runtime overrides and the choice of active table remain unresolved.

| Family | Coverage | Semantics and data quality |
|---|---|---|
| `config/gameLevData_English.json` · `7ae2c66d` | 26 rows | Level, boss selection, experience, escape timing, healing gates, health cap and skill weights. Seven distinct boss indexes. |
| `config/trollLevData_English.json` · `53529389` | 26 rows | Economy bounds, door modifiers, advancement, dice and skill weighting. The breach flag has 14 boolean false, 8 boolean true and 4 strings containing `true&#10;`. Generic truthiness can hide malformed data. |
| `config/trollSkillData_English.json` · `ec75e91b` | 19 rows | Four skill levels and six part values. Type distribution is 12 equipment, 3 transformation, 3 summon and 1 vehicle. |
| `config/gameLevReward.json` · `cdc15cae` | 26 rows | Level-linked dice and gold. Separate from the per-room counters. |
| `/data/equipmentData_English.json` · `58f8f72b` | 90 rows | Six string IDs × 15 levels. Every ID and level pair is unique. Only five type values, so type alone is an ambiguous key. |
| `data/equipmentData.json` · `d1e7cd08` | 90 rows | Includes part and alternate-mode value fields absent from the English table. |
| `config/prefabResConfigPath.json` · `27a500bd` | 19 rows | A registry of names and paths, covering effects and UI elements. |

**Locale risk.** Comparing all 13 localized variants of each progression and skill family after omitting display names, titles and descriptions produced identical remaining rows within each family. Equipment IDs differ. The English table uses six IDs, each repeated across 15 levels. Chinese, SChinese, Japanese, Korean and Russian tables each use 90 distinct IDs. For example, the first three English rows use `100` while the Chinese rows use `101`, `102` and `103`. The English language file itself has 813 rows and 812 unique keys, with `BuildData_frogbed1` repeated. For a new service, give each gameplay item a stable canonical ID and keep translations out of rule lookup.

### Scene inventory

There are 73 JSON files under the asset prefab subtree and 51 under UIJson, comprising 50 dialogs and one view. The counts below include the root and recursively nested `child` nodes. Declared dimensions are component design sizes, independent of the final device viewport.

| Component | Key | Declared size | Nodes | Responsibilities inferred from named children |
|---|---|---:|---:|---|
| Main | `2310a679` | 640×1136 | 8 | Scene startup and update component |
| StartGame | `d2294c54` | 640×1386 | 124 | Modes, selection, settings, sound, shop and notices |
| MatchingUI | `eb9fdf1d` | 640×1386 | 86 | Portraits, mode title, back, start and skin controls |
| BattleUI | `d1be3436` | 640×320 | 156 | Timers, resource counters, health, tasks and contextual controls |
| buildMenu | `c71eb4aa` | 540×180 | 86 | Cost presentation, purchase, upgrades and conditional actions |
| GameOverUI | `9f334a7a` | 640×1386 | 46 | Outcome, awards, reward choice and dismissal |

## 5. Questions that require runtime evidence

| Question | Decisive observation | Why it matters |
|---|---|---|
| Are two seats live in a given mode? | Two independently controlled devices see the same spontaneous action and subsequent state change in the same match. Repeat with the opposite device initiating. | A matching animation or shared ranking cannot demonstrate this. |
| Can the active build override bundled rules? | Compare displayed mode availability and prices in an authorized fresh session with a subsequent session after normal loading. | Changes could explain mismatched data versions. |
| When does income actually start? | Record the resource counter at room entry, arrival, activation and the first regular interval. | Distinguishes animation timing from settlement timing. |
| Does leaving suspend time? | Compare a backgrounded player's return state against a continuously connected player's view. | Determines what reconnect must restore. |
| Is a result durable? | Observe whether a completed match appears exactly once after returning through the normal UI. | Separates a reward animation from a committed result. |

The [multiplayer specification](multiplayer-design.md) resolves these engineering questions for an original game with explicit rules. Its protocol and balance values are design choices.

## 6. Recheck the report against the local APK

Run this read-only Python 3 check from the APK folder. It validates the input, path mapping, map measurements, selected method positions and equipment counts. A different build may require new offsets.

```python
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile
from zlib import crc32
import json

apk = Path("haunteddorm.apk")
assert sha256(apk.read_bytes()).hexdigest() == "5854b7896db7d3114714646add83b793ad9091b5527571ec25a8a44e0a15af98"
root = "assets/cache/stand.alone.version/"
with ZipFile(apk) as archive:
    assert archive.testzip() is None
    paths = archive.read(root + "allfiles.txt").decode().splitlines()
    keys = {path: f"{crc32(path.encode()):08x}" for path in paths}
    table = archive.read(root + "filetable1.txt").decode().splitlines()
    assert len(paths) == len(set(keys.values())) == 526
    assert set(keys.values()) == {row.split()[0] for row in table}
    assert all(root + key in archive.namelist() for key in keys.values())

    def read_json(path):
        return json.loads(archive.read(root + keys[path]))

    maps = read_json("/gameAssets/asset/data/mapsData.json")
    assert len(maps) == 25
    assert sum(len(row) for grid in maps.values() for row in grid) == 41907
    for locale, expected in [("English", 6), ("Chinese", 90), ("Japanese", 90)]:
        rows = read_json(f"/data/equipmentData_{locale}.json")
        assert len(rows) == 90 and len({row["id"] for row in rows}) == expected
    bundle = archive.read(root + keys["/js/bundle.js"]).decode()
    assert bundle.startswith("MatchEvent(", 1651221)
    assert bundle.startswith("SetOthersEconomic(", 1255942)
    assert bundle.startswith("GoldCoinDetection(", 2679722)
print("Build and structural checks passed")
```
