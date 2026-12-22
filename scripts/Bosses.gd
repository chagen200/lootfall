extends RefCounted
## Ten floors, ten keepers. Pure data + pure math so headless tests can assert it.
##
## pattern: "slam"   - close in, ring-telegraph, hit everything inside the ring
##          "frenzy" - faster windup, chains a second slam
##          "summon" - slam then call adds to defend it
##          "charge" - short windup, then bull-rush the player's last position

const LIST := [
    {
        "name": "The Gatekeeper", "pattern": "slam", "hp": 380, "speed": 66.0,
        "color": Color(0.85, 0.25, 0.25), "radius": 165.0, "dmg": 26,
        "line": "The door out is behind me. Come take it.",
    },
    {
        "name": "Marrow Herald", "pattern": "frenzy", "hp": 460, "speed": 74.0,
        "color": Color(0.95, 0.55, 0.35), "radius": 158.0, "dmg": 24,
        "line": "Bones for the road.",
    },
    {
        "name": "The Tallyman", "pattern": "summon", "hp": 520, "speed": 60.0,
        "color": Color(0.55, 0.85, 0.55), "radius": 170.0, "dmg": 27,
        "line": "You owe me interest.",
    },
    {
        "name": "Iron Widow", "pattern": "charge", "hp": 580, "speed": 70.0,
        "color": Color(0.62, 0.7, 0.92), "radius": 150.0, "dmg": 30,
        "line": "Stand still, widowmaker.",
    },
    {
        "name": "Hollow Choir", "pattern": "frenzy", "hp": 640, "speed": 78.0,
        "color": Color(0.8, 0.6, 1.0), "radius": 162.0, "dmg": 28,
        "line": "Sing it back to us.",
    },
    {
        "name": "Butcher of Bells", "pattern": "summon", "hp": 720, "speed": 64.0,
        "color": Color(0.92, 0.72, 0.28), "radius": 175.0, "dmg": 32,
        "line": "Every bell a neck.",
    },
    {
        "name": "Salt Saint", "pattern": "slam", "hp": 800, "speed": 68.0,
        "color": Color(0.88, 0.88, 0.8), "radius": 178.0, "dmg": 34,
        "line": "Pickle the sin out of you.",
    },
    {
        "name": "The Ninth Debt", "pattern": "charge", "hp": 880, "speed": 76.0,
        "color": Color(0.35, 0.85, 0.85), "radius": 155.0, "dmg": 36,
        "line": "Nine payments, none made.",
    },
    {
        "name": "Wormwood Sovereign", "pattern": "frenzy", "hp": 960, "speed": 82.0,
        "color": Color(0.6, 0.9, 0.35), "radius": 168.0, "dmg": 38,
        "line": "Bitterness is a crown.",
    },
    {
        "name": "The Auditor", "pattern": "summon", "hp": 1100, "speed": 70.0,
        "color": Color(0.98, 0.4, 0.6), "radius": 182.0, "dmg": 42,
        "line": "I have read every page you burned.",
    },
]

const PATTERNS := ["slam", "frenzy", "summon", "charge"]
const HP_SLOPE := 0.16
const SPEED_SLOPE := 0.035

## How many keepers exist (one per floor).
func count() -> int:
    return LIST.size()

## Boss record for a floor number, clamped into range, with depth scaling applied.
## floor 1 = raw numbers; every floor past that adds +16% hp and +3.5% speed.
func for_floor(f: int) -> Dictionary:
    var i: int = clampi(f - 1, 0, LIST.size() - 1)
    var r: Dictionary = LIST[i].duplicate(true)
    var k: float = float(i)
    r["floor"] = i + 1
    r["hp"] = int(round(float(r["hp"]) * (1.0 + HP_SLOPE * k)))
    r["speed"] = float(r["speed"]) * (1.0 + SPEED_SLOPE * k)
    r["dmg"] = int(r["dmg"]) + int(round(2.0 * k))
    return r

## Display name for a floor's keeper.
func name_for(f: int) -> String:
    return String(for_floor(f)["name"])

## True when every pattern in the table is one the client knows how to run.
func patterns_valid() -> bool:
    for r in LIST:
        if not PATTERNS.has(String(r["pattern"])):
            return false
    return true
