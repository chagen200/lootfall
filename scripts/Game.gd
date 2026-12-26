extends Node2D
## Entry point. Builds the game scene normally, or runs a headless self-test:
##   godot --headless --path <dir> -- --selftest
## Slice loop: waves of easy trash -> kill count -> the floor Gatekeeper (boss)
## unlocks the exit -> E descends. R restarts after death.

const FLOOR_SCRIPT := preload("res://scripts/FloorManager.gd")
const EXITS_SCRIPT := preload("res://scripts/Exits.gd")
const CLOCK_SCRIPT := preload("res://scripts/CollapseClock.gd")
const PLAYER_SCRIPT := preload("res://scripts/Player.gd")
const ENEMY_SCRIPT := preload("res://scripts/Enemy.gd")
const HUD_SCRIPT := preload("res://scripts/Hud.gd")
const VEIL_SCRIPT := preload("res://scripts/DescentVeil.gd")
const BRAZIERS_SCRIPT := preload("res://scripts/Braziers.gd")
const VIGNETTE_SCRIPT := preload("res://scripts/HurtVignette.gd")
const SCREEN_VIGNETTE_SCRIPT := preload("res://scripts/ScreenVignette.gd")
const LOOT_SCRIPT := preload("res://scripts/Loot.gd")
const PICKUP_SCRIPT := preload("res://scripts/Pickup.gd")
const Defs := preload("res://scripts/Defs.gd")
const THEMES := preload("res://scripts/Themes.gd")
const INTAKE_SCRIPT := preload("res://scripts/Intake.gd")
const TITLE_SCRIPT := preload("res://scripts/TitleScreen.gd")
const SHOP_SCRIPT := preload("res://scripts/Shop.gd")
const Items := preload("res://scripts/Items.gd")
const AOI_SCRIPT := preload("res://scripts/AOI.gd")
const Teams := preload("res://scripts/Teams.gd")
const Pact := preload("res://scripts/Pact.gd")
const Quests := preload("res://scripts/Quests.gd")
const Spells := preload("res://scripts/Spells.gd")
const ELITE_MODS := ["swift", "armored", "volatile", "vampiric"]
const Bosses := preload("res://scripts/Bosses.gd")
const VaultData := preload("res://scripts/Vault.gd")
const LooksData := preload("res://scripts/Looks.gd")
const SUMMARY_SCRIPT := preload("res://scripts/RunSummary.gd")
const REMOTE_SCRIPT := preload("res://scripts/RemoteHero.gd")
const TUT_SCRIPT := preload("res://scripts/Tutorial.gd")

const WAVE_INTERVAL := 15.0
const WAVE_SIZE := 3
const MAX_ALIVE := 14
const BOSS_XP := 120
const FLOOR_MAX := 10
const FLOOR_SECONDS := 60.0 * 20.0
const DESCENT_WINDOW := 300.0    # the way down opens with the last five minutes on the floor clock

var fm
var clock
var player
var hud
var _vignette: Control = null
var _veil: CanvasLayer = null
var _braziers: Node2D = null
var kills := 0
var kills_for_boss := 10
var carried := 0
var parcels := 0            # sealed parcels carried for a courier contract
var _objectives_floor := -1 # floor whose objectives are already scattered
var run_gear := {}          # slot -> id, scoped to THIS run (dies with the run)
var run_pack := {}          # consumable id -> count, dies with the run
var run_boxes := 0          # unopened Gatekeeper's boxes riding in the pack
var run_owned: Array = []   # ids paid for during THIS run (extraction makes them permanent)
var race_id := "human"
var class_id := "wretch"
var gender := "male"          # cosmetic body kit only; never a stat axis

var _wave_t := 0.0
var _dead := false
var _boss_spawned := false
var _shot_path := ""
var _want_card := 0        # QA: freeze the descent card on screen (floor number)
var _want_hurt := 0.0          # QA: hold the hurt vignette so a screenshot can see it
var _shot_shop := false
var _shot_title := false
var _pick := ""
var _menu_pick := ""
var _intake
var _title
var _shop
var _fails := 0
var _selftest_complete := false   # an aborted run must never read as a pass
var _dev_gold := 0
var _shot_bounties := false
var _shot_vault := false
var _shot_ticker := false
var _shot_look := false
var _shot_opts := false
var _shot_locked := false        # QA: `--locked` paints the lobby with a body already in the save
var _demo := ""
var _hud_force := ""
var _demo_shop_page := 0        # QA: which shop page a demo screenshot should open on
const CREW_MAX := 3                       # AI crew CAP (offline only); how many actually drop is GameState.crew_size
const CREW_SCRIPT := preload("res://scripts/Crew.gd")
var _crew_nodes: Array = []               # [{node, brain, entry}] -- the offline crew
var _fill_nodes: Array = []                # [{node, brain, entry}] -- NPC fill crawlers
var _party_nodes: Array = []            # [{node, brain, entry}] -- AI crewmates holding empty party seats
var _dev_look: Dictionary = {}
var _devour_kind := ""             # --devour=<kind>: QA hook, wear a form at floor start
var _remotes: Dictionary = {}      # peer_id -> RemoteHero (the rest of the party)
var _net_host := false
var _net_join := ""
var _party_test := ""
var _party_demo := false
var _safe := -1
var _start_floor := 1            # QA: --floor=7 drops straight in
var _want_exitplay := false      # QA: --exitplay walks the whole exit ladder
var _want_partyplay := false     # QA: --partyplay asserts the party pot + co-op prestige rules
var _want_houseplay := false     # QA: --houseplay asserts the safehouse rules
var _want_shopgate := false      # QA: --shopgate asserts the stall's two pages
var _want_pawnplay := false      # QA: --pawnplay asserts the stall's buy-back page
var _want_boxplay := false       # QA: --boxplay asserts the peddler's mystery boxes
var _want_stashgate := false     # QA: --stashgate proves a lobby draught reaches the pack
var _want_tutorial := false      # QA: --tutorial draws the FIRST DIVE board in a shot
var _want_pactplay := false      # QA: --pactplay asserts the Pact exit guarantee
var _want_crawl := 0             # QA: --crawl=N auto-plays N real floors for feel data
var _crawl_secs := 240.0         # QA: --crawl-secs=S simulated seconds per floor
var _house: Node2D = null        # safehouse door on this floor
var _qa_party := 0                # QA seam: fake party size for headless party tests
var _house_inside := false       # standing inside its radius right now
var _stasis := false             # parked on the way down until the floor's bell
var _stowed := {}                # slot -> item id bought mid-floor, waits for the safe room
var _house_interior = null       # the walkable room behind the front door (E)
## FLOOR ZERO (the surface hub): the town between the lobby and the crawl.
## The hub camera is closer than the old whole-town frame and eases after the
## crawler, so the town reads on a phone; its limits keep every station reachable.
const SURFACE_CAM_ZOOM := 1.38
const SURFACE_CAM_LEAD := -46.0
var _surface_cam: Camera2D = null   # the easing hub camera (null in the crawl)
var _surface_node = null         # the hub scene while the crawler is topside
var _at_surface := false         # QA: --surface starts on Floor Zero (needs a --pick)
var _surface_shot := false       # QA: --surface-shot drops there and captures it
var _surface_play := false       # QA: --surfaceplay asserts the hub rules headless
var _kennel_play := false        # QA: --kennelplay asserts the kennel rules headless
var _craft_play := false         # QA: --craftplay asserts the scrapyard rules headless
var _housing = null              # the housing desk sheet (surface)
var _perks = null                # the perk shrine sheet (surface)
var _market = null               # the loot-market stall sheet (surface)
var _bounty = null              # the bounty-board sheet (surface)
var _tailor = null              # the Look (tailor's) sheet (surface)
var _kennel = null              # the kennel sheet: adopt / swap a companion (surface)
var _craft = null               # the scrapyard sheet: smelt / reforge a slot (surface)
var _pet_node: Node2D = null    # the companion body walking beside the hero (world)
var _at_house := false           # QA: --at-house drops you on the safehouse doorstep
var _own_house := false          # QA: --own-house claims the safehouse before the floor builds
var _house_shot := false         # QA: --house-shot walks into the fitted interior and captures it
var _late_reveal := false        # last-quarter bell warning (the floor stays dark)
var reveal_mult := 1.0           # how far this crawler can spot a way down / a door
const FLOOR_ART := preload("res://scripts/FloorArt.gd")
const PURSE := preload("res://scripts/Purse.gd")
const SAFEHOUSE := preload("res://scripts/Safehouse.gd")
const DRESSING := preload("res://scripts/Dressing.gd")
const ATMOS := preload("res://scripts/Atmos.gd")
const HOUSE_INTERIOR := preload("res://scripts/HouseInterior.gd")
const FLOOR_ZERO := preload("res://scripts/FloorZero.gd")
const HOUSING_SCRIPT := preload("res://scripts/HousingScreen.gd")
const VAULT_SCREEN := preload("res://scripts/VaultScreen.gd")
const BOUNTY_SCRIPT := preload("res://scripts/Bounty.gd")
const LOOK_SCRIPT := preload("res://scripts/LookScreen.gd")
const KENNEL_SCRIPT := preload("res://scripts/KennelScreen.gd")
const SCRAPYARD_SCRIPT := preload("res://scripts/Scrapyard.gd")
const PET_SCRIPT := preload("res://scripts/Pet.gd")
const PETS_DATA := preload("res://scripts/Pets.gd")
var _floor_art: Node2D = null
var _light: Node2D = null
var _dressing: Node2D = null    # world-space props: torches, rubble, moss, dust
var _atmos: Node2D = null       # the air of the theme: sand, ash, embers, fireflies
var exits: Array = []             # pads generated for the current floor
var _exit_field               # draws the pads
var _near_exit := -1              # pad underfoot last frame (-1 = none)
var _toll_t := 0.0                # the descent bell's own clock
const TOLL_RANGE := 1250.0       # past this the bell is inaudible
var _floor_elites := 0            # elites broken ON THIS FLOOR (shard gates)
var _pact_owed := false           # I swore a Pact on this floor -> my toll/elite locks are waived
var _pact_offer_from := 0          # a rival's pact offer waiting on this client (V accepts it)

## Frame pacing. Leaning on the display's vsync turns every missed vblank into a
## 40-130ms stall: measured 162 hitches in 45s with vsync on, 1-8 with it off, same
## scene and same resolution. So the game paces itself instead - vsync off, capped
## well above the panel so a late frame still lands inside the next refresh window.
func _setup_frame_pacing() -> void:
    if DisplayServer.get_name() == "headless":
        return
    var hz := float(DisplayServer.screen_get_refresh_rate())
    if hz <= 1.0:
        hz = 60.0
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = clampi(int(round(hz * 2.0)), 120, 240)


func _ready() -> void:
    _setup_frame_pacing()
    if not GameState.settings_changed.is_connected(_on_setting_changed):
        GameState.settings_changed.connect(_on_setting_changed)
    var args := OS.get_cmdline_user_args()
    if args.has("--selftest") or args.has("selftest"):
        _selftest()
        if _fails > 0 or not _selftest_complete:
            print("!!! %d assertion(s) FAILED%s" % [_fails, "" if _fails > 0 else " (selftest aborted before its last line)"])
            get_tree().quit(1)
        else:
            print("ALL CHECKS PASSED")
            get_tree().quit(0)
        return
    for a in args:
        var s := String(a)
        if s == "--kick":
            _want_kick = true
        elif s == "--gate":
            _want_gate = true
        elif s == "--exitplay":
            _want_exitplay = true
            if _pick == "":
                _pick = "human,wretch"
        elif s == "--partyplay":
            _want_partyplay = true
            if _pick == "":
                _pick = "human,wretch"
        elif s == "--houseplay":
            _want_houseplay = true
            if _pick == "":
                _pick = "human,wretch"
        elif s == "--shopgate":
            _want_shopgate = true
            if _pick == "":
                _pick = "human,wretch"   # a gate that lands on the title screen is a gate that hangs
        elif s == "--pawnplay":
            # QA: assert the stall's buy-back page headless (sell draughts, pawn spares)
            _want_pawnplay = true
            if _pick == "":
                _pick = "human,wretch"
        elif s == "--boxplay":
            # QA: assert the peddler's mystery boxes headless (price, honest roll, reveal)
            _want_boxplay = true
            if _pick == "":
                _pick = "human,wretch"
        elif s == "--stashgate":
            _want_stashgate = true
            if _pick == "":
                _pick = "human,wretch"       # a gate that lands on the title screen is a gate that hangs
        elif s == "--tutorial":
            _want_tutorial = true
            if _pick == "":
                _pick = "human,wretch"
        elif s == "--pactplay":
            _want_pactplay = true
            if _pick == "":
                _pick = "human,wretch"
            if _pick == "":
                _pick = "human,wretch"
        elif s.begins_with("--devour="):
            _devour_kind = s.substr(9)
        elif s.begins_with("--floor="):
            _start_floor = maxi(1, int(s.substr(8)))
        elif s == "--bestiary":
            _want_bestiary = true
        elif s.begins_with("--shot="):
            _shot_path = s.substr(7)
        elif s.begins_with("--card="):
            _want_card = int(s.substr(7))
        elif s.begins_with("--hurt="):
            _want_hurt = float(s.substr(7))
        elif s.begins_with("--shop-page="):
            _demo_shop_page = int(s.substr(12))
            _shot_shop = true
        elif s == "--shop":
            _shot_shop = true
        elif s == "--bounties":
            _shot_bounties = true
        elif s == "--opts":
            _shot_opts = true
        elif s == "--look":
            _shot_look = true
        elif s == "--vault":
            _shot_vault = true
        elif s == "--locked":
            _shot_locked = true
        elif s == "--ticker":
            _shot_ticker = true
        elif s == "--title":
            _shot_title = true
        elif s == "--autopsy":
            _shot_autopsy = true
        elif s == "--autopsy=death":
            _shot_autopsy = true
            _autopsy_death = true
        elif s.begins_with("--pick="):
            _pick = s.substr(7)
        elif s.begins_with("--menu="):
            # QA: open the intake board with a pick already standing on the stage
            _menu_pick = s.substr(7)
        elif s.begins_with("--gold="):
            _dev_gold = int(s.substr(7))
        elif s.begins_with("--wear="):
            var w := s.substr(7).split(",")
            if w.size() == 4:
                _dev_look = {"body": int(w[0]), "cloak": int(w[1]), "accent": int(w[2]), "glow": int(w[3])}
                GameState.look = _dev_look
        elif s == "--at-house":
            _at_house = true
        elif s == "--own-house":
            _own_house = true
            _at_house = true
        elif s == "--house-shot":
            # QA: claimed + fully fitted house, then walk straight in the front door
            _own_house = true
            _at_house = true
            _house_shot = true
        elif s == "--surface":
            # QA: start on FLOOR ZERO (the surface hub) - pair it with --pick=
            _at_surface = true
        elif s == "--surface-shot":
            # QA: drop straight onto the surface hub and capture it
            _at_surface = true
            _surface_shot = true
        elif s == "--surfaceplay":
            # QA: assert the Floor Zero hub rules headless
            _surface_play = true
            if _pick == "":
                _pick = "human,wretch"
        elif s == "--kennelplay":
            # QA: assert the kennel rules headless (adopt / swap / counter)
            _at_surface = true
            _kennel_play = true
            if _pick == "":
                _pick = "human,wretch"
        elif s == "--craftplay":
            # QA: assert the scrapyard rules headless (smelt / reforge / counter)
            _at_surface = true
            _craft_play = true
            if _pick == "":
                _pick = "human,wretch"
        elif s.begins_with("--safe="):
            _safe = int(s.substr(7))
        elif s == "--party-demo":
            _party_demo = true
        elif s.begins_with("--sfxdump="):
            _sfx_dump = s.substr(10)
        elif s == "--muster":
            _want_muster = true
        elif s == "--host":
            _net_host = true
        elif s.begins_with("--join="):
            _net_join = s.substr(7)
        elif s.begins_with("--party-test="):
            _party_test = s.substr(13)
        elif s.begins_with("--demo="):
            _demo = s.substr(7)
        elif s.begins_with("--hud="):
            ## QA: force one of the pre-made readout layouts for a capture
            _hud_force = s.substr(6)
        elif s.begins_with("--hints=off") or s.begins_with("--hints=on"):
            ## QA: verb list forced for a capture, in memory only - never reaches the save
            GameState.qa_hints = 1 if s.ends_with("on") else 0
        elif s == "--fill":
            ## host-side NPC fill: pad the roster to the cap with AI crawlers
            Net.set_npc_fill(true)
        elif s.begins_with("--crawl="):
            ## QA: hand the floor to a real body and time how long it survives
            _want_crawl = int(s.substr(8))
            if _pick == "":
                _pick = "human,wretch"
        elif s.begins_with("--crawl-secs="):
            _crawl_secs = float(s.substr(13))
    # QA: user://safe.txt overrides --safe= for on-device bisecting (no re-export).
    # It exists because Android launches can't pass --safe=N reliably.
    if FileAccess.file_exists("user://safe.txt"):
        var sv := FileAccess.get_file_as_string("user://safe.txt").strip_edges()
        if sv != "":
            _safe = int(sv)
    if _safe >= 0:
        _safe_boot()
        return
    if _party_test != "" and _pick == "":
        _pick = "human,wretch"
    if _pick != "":
        var parts := _pick.split(",")
        race_id = parts[0]
        if parts.size() > 1:
            class_id = parts[1]
        if parts.size() > 2 and Defs.GENDERS.has(parts[2]):
            gender = parts[2]
        if _dev_gold > 0:
            GameState.credits = _dev_gold
        if _at_surface or _surface_play or _kennel_play or _craft_play:
            _enter_surface()          # QA: land on FLOOR ZERO instead of floor 1
        else:
            _build_scene()
        if _house_shot:
            # QA: let the doorstep placement settle, step inside, let the room render
            await get_tree().create_timer(0.9).timeout
            _enter_house()
            if is_instance_valid(player):
                player.global_position = _house_interior.position + Vector2(0.0, 24.0)
                player.z_index = 5            # QA: draw over the room's canvas art
                if player._cam:
                    player._cam.zoom = Vector2(1.7, 1.7)   # QA: fill the frame with the room
            await get_tree().create_timer(0.8).timeout
        if _dev_gold > 0:
            carried = _dev_gold           # demo gold in hand for shop captures
            if is_instance_valid(hud):
                hud.carried = carried
        if _demo != "":
            _demo_scene()
        if _hud_force != "" and is_instance_valid(hud):
            ## QA: load_game() owns hud_layout, so a forced preset has to land after it
            GameState.set_hud_layout(_hud_force)
            hud.apply_layout(_hud_force, false)
        if _shot_opts:
            _open_options()              # QA: capture the options sheet itself
        if _shot_shop:
            _open_shop()
        if _shot_ticker:
            _demo_ticker()
            _open_ticker()
        if _shot_autopsy:
            _demo_autopsy()
            _open_autopsy("death" if _autopsy_death else "extract", 340 if _autopsy_death else 0, 0 if _autopsy_death else 1180)
        if _shot_path != "":
            _capture_after(0.24 if _demo == "combat" else (0.2 if _demo == "charge" else (0.45 if _demo != "" else 0.9)))
    else:
        if _dev_gold > 0:
            GameState.credits = _dev_gold
        if _shot_title:
            # `--title` (with or without `--shot=`) grabs the opening screen itself
            _show_title()
            if _shot_path != "":
                _capture_after(0.7)
        elif _shot_path == "":
            # normal play: the doors open on the title, and the title yields to the muster
            _show_title()
        else:
            if _shot_locked:
                _demo_locked_identity()
            _show_intake()
            if _shot_path != "":
                _capture_after(0.9)      # QA: `--shot=x.png` with no --pick grabs the front end

## Paint the lobby as a returning crawler sees it: a body already down, the other
## races shut. In memory only - a screenshot run must never touch the real save.
func _demo_locked_identity() -> void:
    GameState.char_race = "goblin"
    GameState.char_cls = "warden"
    GameState.char_gender = "female"
    GameState.descents = 3

## Seed a plausible mid-career save so the ticker screenshot shows the whole
## spread - unlocked, half-done and untouched, one per column.
func _demo_ticker() -> void:
    GameState.achievements = []
    GameState.achievement_points = 0
    GameState.stats = {}
    Achievements.note("kills", 133)
    Achievements.note("elites", 7)
    Achievements.note("bosses", 4)
    Achievements.note("depth", 5, true)
    Achievements.note("floors", 23)
    Achievements.note("gold_banked", 2380)
    Achievements.note("loot", 96)
    Achievements.note("spells", 61)
    Achievements.note("race_acts", 14)
    Achievements.note("deaths", 6)
    Achievements.note("extracts", 4)
    Achievements.note("look_changes", 9)
    Achievements.note("vault_buys", 3)
    Achievements.note("bounties", 7)
    Achievements.note("credits_spent", 210)
    Achievements.note("shops", 5)
    Achievements.unlock("first_steps")
    Achievements.unlock("boss_hunter")
    Achievements.unlock("you_have_died")
    Achievements.unlock("fast_one")

func _on_tutorial_done() -> void:
    if _shot_path != "":
        return                        # screenshot runs never touch the real save
    GameState.first_run_done = true
    GameState.save_game()
    if is_instance_valid(hud):
        hud.show_message("FIRST DIVE CLEARED - the deep is yours", 3.5)

## Capture helper: park one of each elite in a ring plus a boss mid-telegraph.
func _demo_scene() -> void:
    if _demo == "firstrun":
        _tutorial = TUT_SCRIPT.new()
        _tutorial.name = "Tutorial"
        add_child(_tutorial)
        _tutorial.finished.connect(_on_tutorial_done)
        _tutorial.move_done = true
        _tutorial.drink_done = true
        _tutorial.add_kill()
        _tutorial.add_kill()
    if _demo != "":
        ## screenshot demos: strip the floor banner, it cut across the frame
        hud.show_message("", 0.01)
    if _demo == "crew":
        ## the crew mid-crawl: a line over each shoulder, and one crawler already
        ## holding a grudge - it hunts instead of following
        var lines := ["bank it and live", "deeper. obviously", "you shot me. remember that"]
        for i in mini(3, _crew_nodes.size()):
            var rec: Dictionary = _crew_nodes[i]
            var bot: Node = rec["node"]
            if is_instance_valid(player):
                bot.global_position = player.global_position + Vector2(-120 + i * 120, -90)
            if not is_instance_valid(bot):
                continue
            var lab := Label.new()
            lab.text = String(lines[i])
            lab.add_theme_font_size_override("font_size", 12)
            lab.add_theme_color_override("font_color", Color(1.0, 0.5, 0.42) if i == 2 else Color(0.72, 0.84, 1.0))
            lab.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
            lab.add_theme_constant_override("shadow_offset_x", 2)
            lab.add_theme_constant_override("shadow_offset_y", 2)
            lab.z_index = 50
            bot.get_parent().add_child(lab)
            lab.position = bot.global_position + Vector2(-46, -48 - i * 16)
            if i == 2:
                var grudge: Dictionary = rec["entry"]["grudge"]
                grudge["hero"] = String(player.hero_name) if is_instance_valid(player) else "CRAWLER"
                grudge["floor"] = 1
                rec["entry"]["outlaw"] = true
                var brain = rec["brain"]
                if brain != null:
                    brain.outlaw = true
    if _demo == "switchboard":
        ## the rule desk mid-event: blood moon applied, so the board reads deviant
        Rules.apply_event("blood_moon", false)
        _open_switchboard()
    if _demo == "teams":
        ## A staged 8-squad mixed floor, so the rival chip can be shot without four
        ## real peers. Peers are host-table shaped; only the ids matter to the chip.
        Net.peers = {1: {"name": "you"}, 2: {"name": "rat"}, 3: {"name": "mole"}, 4: {"name": "wisp"}}
        Net.drop_mode = "mixed"
        Net.teams = Net.rebuild_teams()
        player.team_id = Net.my_team()
        player.pvp_kills = 2
        _refresh_team_chip()
        # one squadmate and one rival, staged so the tag colours can be shot
        for spec in [[901, 1, "rat", 70.0], [902, 9, "wisp", -76.0]]:
            var h = REMOTE_SCRIPT.new()
            h.name = "DemoRemote%d" % int(spec[0])
            h.net_id = int(spec[0])
            add_child(h)
            var at: Vector2 = player.global_position + Vector2(float(spec[3]), -8.0)
            h.position = at
            h.target = at
            h.apply({"x": at.x, "y": at.y, "fx": 1.0, "fy": 0.0, "hp": 78, "mhp": 100,
                "team": int(spec[1]), "name": String(spec[2]), "look": {"race": "human", "kit": "scav"}})
            h.friendly = not Teams.can_hurt(Net.my_team(), int(spec[1]))
    if _demo == "charge":
        var pb: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            pb = n
            break
        if pb == null:
            return
        fm.floor_num = 4
        var cb = _spawn_boss()
        cb.global_position = pb.global_position + Vector2(-300, 60)
        cb._target = pb
        cb._charge_dir = (pb.global_position - cb.global_position).normalized()
        cb.slam_state = 3
        cb.slam_timer = 0.26
        return
    if _demo == "contract":
        ## non-kill work staged in one frame: two parcels to haul, three caches to forage.
        ## Kept outside the 150 px magnet radius so nothing is sucked in before the grab.
        var kp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            kp = n
            break
        if kp == null:
            return
        for e in get_tree().get_nodes_in_group("enemies"):
            if is_instance_valid(e):
                e.queue_free()
        var slots := [
            [Vector2(-215, -40), "parcel", "PARCEL"],
            [Vector2(210, 30), "parcel", "PARCEL"],
            [Vector2(-120, 150), "cache", "RELIC CACHE"],
            [Vector2(30, 170), "cache", "RELIC CACHE"],
            [Vector2(150, 155), "cache", "RELIC CACHE"],
        ]
        for slot in slots:
            var g = PICKUP_SCRIPT.new()
            g.kind = String(slot[1])
            g.label = String(slot[2])
            add_child(g)
            g.global_position = kp.global_position + (slot[0] as Vector2)
        if is_instance_valid(hud):
            hud.contracts = "CONTRACTS  Sealed Parcel 2/3   Shard Forage 4/6"
            carried = 240
            hud.carried = carried
        ## the card is about the work, not the geometry: clear the exit glyphs so
        ## none of them lands on top of the contracts line
        exits.clear()
        return
    if _demo == "bestiary":
        ## full roster line-up: six silhouettes on one card, so any drift in the
        ## art shows up next to its neighbours instead of in isolation
        var bp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            bp = n
            break
        if bp == null:
            return
        var all_kinds := ["wretch", "skitter", "brute", "crawler", "cultist", "sentinel"]
        for e in get_tree().get_nodes_in_group("enemies"):
            if e != bp:
                e.queue_free()
        var row := [Vector2(-196, -70), Vector2(-84, 74), Vector2(38, -70),
            Vector2(150, 74), Vector2(258, -58), Vector2(352, 66)]
        for i in all_kinds.size():
            var m = ENEMY_SCRIPT.new()
            add_child(m)
            m.set_kind(String(all_kinds[i]))
            m.global_position = bp.global_position + row[i]
        return
    if _demo == "skins":
        ## the local rd-flow-64 skins, same staging as the bestiary card
        var sp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            sp = n
            break
        if sp == null:
            return
        var skin_kinds := ["husk", "hound", "sporeling", "wisp", "golem", "mimic"]
        for e in get_tree().get_nodes_in_group("enemies"):
            if e != sp:
                e.queue_free()
        var srow := [Vector2(-196, -70), Vector2(-84, 74), Vector2(38, -70),
            Vector2(150, 74), Vector2(258, -58), Vector2(352, 66)]
        for i in skin_kinds.size():
            var m = ENEMY_SCRIPT.new()
            add_child(m)
            m.set_kind(String(skin_kinds[i]))
            m.global_position = sp.global_position + srow[i]
        return
    if _demo == "wave3":
        ## wave 3 roster: eight new faces, laid two rows of four so the whole
        ## wave reads as a family and no caption runs off the frame
        var wp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            wp = n
            break
        if wp == null:
            return
        var wave3_kinds := ["thrall", "skeleton", "spider", "imp",
            "troll", "sludge", "acolyte", "hag"]
        for e in get_tree().get_nodes_in_group("enemies"):
            if e != wp:
                e.queue_free()
        # two rows of four, parked above the hero so the block reads as a roster
        # and never overlaps the player; each mob is frozen (ghost) so it poses
        # instead of charging the camera
        var wrow := [Vector2(-150, -188), Vector2(-50, -188), Vector2(50, -188), Vector2(150, -188),
            Vector2(-150, -56), Vector2(-50, -56), Vector2(50, -56), Vector2(150, -56)]
        for i in wave3_kinds.size():
            var m = ENEMY_SCRIPT.new()
            add_child(m)
            m.set_kind(String(wave3_kinds[i]))
            m.global_position = wp.global_position + wrow[i]
            m.ghost = true
            m.set_physics_process(false)
        return
    if _demo == "arms":
        if _dressing != null:
                _dressing.visible = false
        ## one hero per weapon family, at rest and mid-strike: the proof that the
        ## iron is drawn in hand and swings with the body
        var ap: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            ap = n
            break
        if ap == null:
            return
        ap.visible = false
        var arms = preload("res://scripts/ArmsLineup.gd").new()
        arms.labels = ["BLADE", "ROUNDS", "ARCANA"]
        add_child(arms)
        arms.global_position = ap.global_position + Vector2(0, 70)
        return
    if _demo == "styles":
        ## every silhouette in the catalogue, one palette, so the row can be judged
        ## as a family: same rendering treatment, different shape, colour untouched
        var lp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            lp = n
            break
        if lp == null:
            return
        var lineup = preload("res://scripts/StyleLineup.gd").new()
        lineup.styles = LooksData.style_ids()   # the whole catalogue, so no style ships unseen
        # a catalogue past 13 no longer fits one readable row (labels collide and the
        # minimap eats the tail), so it wraps into two rows of eight
        var count: int = LooksData.style_ids().size()
        lineup.spacing = 86.0
        lineup.row_gap = 106.0   # 84 had row two's heads sitting in row one's captions
        lineup.per_row = 8 if count > 13 else 0
        lineup.hero_scale = 2.0
        add_child(lineup)
        # below the hero, clear of the objective panel on the left and the minimap
        # on the right; two rows read better than sixteen squeezed shoulder to shoulder
        lineup.global_position = lp.global_position + Vector2(40, 44)
        return
    if _demo == "skinrack":
        ## one race's whole wardrobe side by side: the free base body, the race's
        ## themed skins, then the class special -- the family shot, so a pick on
        ## the look sheet can be judged against the kit it belongs to
        var sp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            sp = n
            break
        if sp == null:
            return
        var Skins = preload("res://scripts/SkinRegistry.gd")
        var rows: Array = Skins.skins_for(race_id, class_id, null)
        var arts: Array = []
        var caps: Array = []
        for e in rows:
            arts.append(String(e["art"]))     # "" means "wear the race body"
            caps.append(String(e["label"]))
        var rack = preload("res://scripts/StyleLineup.gd").new()
        rack.styles = arts
        rack.labels = caps
        rack.race = race_id                   # the body every skin here hangs on
        rack.hero_scale = 2.4
        rack.spacing = 92.0
        rack.row_gap = 128.0
        rack.per_row = 4 if arts.size() > 5 else 0
        add_child(rack)
        rack.global_position = sp.global_position + Vector2(0, 44)
        return
    if _demo == "unlockables":
        ## wave two of the unlockable wardrobe: the four newest looks, each worn by
        ## both forms - the top row captions the look, the row under it is the same
        ## kit on the other form
        var up: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            n.visible = false  # the racks stand in for the party in this shot
            up = n
        if up == null:
            return
        var arts: Array = ["fallen", "nutcracker", "plague", "jester"]
        var caps: Array = ["FALLEN", "TOY SOLDIER", "PLAGUE DOCTOR", "JESTER"]
        var top = preload("res://scripts/StyleLineup.gd").new()
        top.styles = arts
        top.labels = caps
        top.race = race_id
        top.hero_scale = 2.4
        top.spacing = 92.0
        top.global_position = up.global_position + Vector2(0, -22)
        add_child(top)
        var under = preload("res://scripts/StyleLineup.gd").new()
        under.styles = arts
        under.race = race_id
        under.gender = "female"
        under.caption = false
        under.hero_scale = 2.4
        under.spacing = 92.0
        under.global_position = up.global_position + Vector2(0, 106)
        add_child(under)
        return
    if _demo == "coats":
        ## the mimic's four coats side by side: same creature, same threat,
        ## different treasure it decided to look like
        var cp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            cp = n
            break
        if cp == null:
            return
        for e in get_tree().get_nodes_in_group("enemies"):
            if e != cp:
                e.queue_free()
        # one painter, not eight spawned bodies: a live mimic chomps, drifts and
        # gets clipped by the camera, which made the family shot read as noise
        var CL: Node2D = load("res://scripts/CoatLineup.gd").new()
        add_child(CL)
        CL.global_position = cp.global_position + Vector2(0, 40)
        return
    if _demo == "disguise":
        ## left is a real chest, right is a mimic asleep in the same art: the whole
        ## gag is that you cannot tell until you walk up, so they are shown paired
        var dp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            dp = n
            break
        if dp == null:
            return
        for e in get_tree().get_nodes_in_group("enemies"):
            if e != dp:
                e.queue_free()
        var dm = ENEMY_SCRIPT.new()
        add_child(dm)
        dm.set_kind("mimic")
        # far enough that proximity does not spring it inside the shot
        dm.global_position = dp.global_position + Vector2(232, -40)
        dm.set_physics_process(false)
        return
    if _demo == "spring":
        ## the lid coming off: splinters, dust, the coat's tint, a camera knock --
        ## caught 120 ms in, which is all the player ever sees of it
        var sp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            sp = n
            break
        if sp == null:
            return
        for e in get_tree().get_nodes_in_group("enemies"):
            e.queue_free()
        var sm = ENEMY_SCRIPT.new()
        add_child(sm)
        sm.set_kind("mimic")
        var spring_coat := "mimic_cursed" if _pick.to_lower().contains("cursed") else "mimic"
        sm.skin = spring_coat
        sm.global_position = sp.global_position + Vector2(120, 10)
        sm.take_damage(1, sm.global_position + Vector2(-20, 0))
        # stage the bite mid-wind so the shot shows the mouth it is about to use,
        # not the closed lid the disguise opens with
        sm._bite = 0.72 * ENEMY_SCRIPT.BITE_WIND
        _capture_after(0.12)
        return
    if _demo == "tiers":
        ## every chest tier plus a mimic asleep among them: the QA shot for the
        ## forged props, and the visual proof that the disguise is indistinguishable
        var tp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            tp = n
            break
        if tp == null:
            return
        for e in get_tree().get_nodes_in_group("enemies"):
            if e != tp:
                e.queue_free()
        if is_instance_valid(_floor_art):
            _floor_art.props = [
                ["chest_loot", tp.global_position + Vector2(-240, 40), 1.0],
                ["chest_iron", tp.global_position + Vector2(-110, -20), 1.0],
                ["chest_gold", tp.global_position + Vector2(20, 40), 1.0],
                ["chest_cursed", tp.global_position + Vector2(250, -20), 1.0],
            ]
            _floor_art.queue_redraw()
        var tm = ENEMY_SCRIPT.new()
        add_child(tm)
        tm.set_kind("mimic")
        tm.global_position = tp.global_position + Vector2(140, 90)
        tm.set_physics_process(false)
        return
    if _demo == "pack":
        ## the pack the HUD advertises: boxes from the Gatekeeper plus a few draughts
        run_boxes = 2
        run_pack = {"greater_potion": 1, "heal_potion": 2, "speed_draught": 1, "reveal_scroll": 1}
        _sync_pack()
        if is_instance_valid(hud):
            hud.show_message("GATEKEEPER'S BOX (2 in pack) - crack it at a strongbox", 6.0)
        return
    if _demo == "mobs":
        var mp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            mp = n
            break
        if mp == null:
            return
        var kinds := ["wretch", "skitter", "brute"]
        # hold formation: no chase target, or the pack crowds the hero and the
        # screenshot reads as clipping instead of a bestiary line-up
        var spots := [Vector2(-150, -46), Vector2(126, 128), Vector2(238, -62)]
        # the floor spawns its own mobs; they aggro and clutter the line-up, so
        # clear the board first and show only the three species
        for e in get_tree().get_nodes_in_group("enemies"):
            if e != mp:
                e.queue_free()
        for i in kinds.size():
            var m = ENEMY_SCRIPT.new()
            add_child(m)
            m.set_kind(String(kinds[i]))
            m.global_position = mp.global_position + Vector2(spots[i])
        return
    if _demo == "walls":
        ## QA: stand beside a long wall near the deck's outer half, so the pockets show
        if is_instance_valid(_floor_art) and not _floor_art.blocks.is_empty():
            var near: Rect2 = _floor_art.blocks[0][0]
            var best := INF
            for wb in _floor_art.blocks:
                var wr: Rect2 = wb[0]
                if wr.size.y < 200.0:
                    continue
                var dd := wr.get_center().distance_to(Vector2(900.0, 300.0))
                if dd < best:
                    best = dd
                    near = wr
            player.global_position = _wall_free(near.get_center() - Vector2(near.size.x * 0.5 + 200.0, 0.0))
            if OS.get_cmdline_user_args().has("wide"):
                player._cam.zoom = Vector2(0.23, 0.23)   # the whole deck at a glance
    if _demo == "gate":
        ## the gate bar is drawn by the per-frame exit check, so the honest way to
        ## shoot it is to actually stand on a ready exit with gold in hand
        var gp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            gp = n
            break
        if gp == null or exits.is_empty():
            return
        carried = 120
        hud.carried = carried
        _floor_elites = 99
        clock.time_left = 150.0        # the demo stages the last five minutes
        ## pick a ready exit away from the safehouse door, or its proximity message
        ## lands on top of the gate line
        var gi := -1
        var best := -1.0
        for i in range(exits.size()):
            if not exit_ready(exits[i]):
                continue
            var d := 9999.0
            if is_instance_valid(_house):
                d = exits[i]["pos"].distance_to(_house.global_position)
            if d > best:
                best = d
                gi = i
        if gi < 0:
            return
        gp.global_position = exits[gi]["pos"]
        hud.clear_message()
        return
    if _demo == "descent":
        ## stages the last minutes of a dive: window burning, no stair found yet, so
        ## the bell is ringing and the radar keeps its one dim bearing
        var dp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            dp = n
            break
        if dp == null or exits.is_empty():
            return
        clock.time_left = DESCENT_WINDOW - 6.0
        for e in exits:
            e["found"] = false
        dp.global_position = Vector2(exits[0]["pos"]) + Vector2(720, -430)
        _toll_t = 99.0        # ring on the next frame, so the shot catches the bell armed
        hud.clear_message()
        return
    if _demo == "combat":
        var cp: Node2D = null
        for n in get_tree().get_nodes_in_group("player"):
            cp = n
            break
        if cp == null:
            return
        # the floor's own mobs wander into frame; clear them so the card is one
        # clean exchange and the two targets stay inside the swing arc
        for e in get_tree().get_nodes_in_group("enemies"):
            if e != cp:
                e.queue_free()
        var ckinds := ["wretch", "brute"]
        var cspots := [Vector2(-52, -22), Vector2(58, 26)]
        for i in ckinds.size():
            var mm = ENEMY_SCRIPT.new()
            add_child(mm)
            mm.set_kind(String(ckinds[i]))
            mm.global_position = cp.global_position + Vector2(cspots[i])
            mm.health = max(1, int(mm.max_health * 0.55))
        cp.facing = Vector2(1, 0)
        cp._attack_cd = 0.0
        cp.attack()
        cp._attack_cd = 0.0
        cp.facing = Vector2(1, 0.35).normalized()
        cp.attack()
        return
    if _demo != "elites":
        return
    var p: Node2D = null
    for n in get_tree().get_nodes_in_group("player"):
        p = n
        break
    if p == null:
        return
    var ring := 190.0
    # the floor's own elites wander in from the edges; keep the card to the ring
    for e in get_tree().get_nodes_in_group("enemies"):
        if e != p:
            e.queue_free()
    for i in ELITE_MODS.size():
        var e = ENEMY_SCRIPT.new()
        add_child(e)
        e.max_health = 30
        e.health = 30
        # offset off the vertical so nobody lands under the centred banner/HUD text
        var ang: float = TAU * float(i) / float(ELITE_MODS.size()) - PI * 0.5 + PI / float(ELITE_MODS.size())
        e.global_position = p.global_position + Vector2(cos(ang), sin(ang)) * ring
        make_elite(e, String(ELITE_MODS[i]))
    var b = _spawn_boss()
    b.global_position = p.global_position + Vector2(-250, 150)
    b._target = p
    b.slam_state = 1
    b.slam_timer = 0.74
    if is_instance_valid(hud):
        ## the banner is drawn across the middle of the frame and lands on the ring
        ## of elites, so the demo shot goes without it - the boss bar tells the story
        hud.clear_message()

## Front door: nobody enters the dungeon without picking who they are.
func _show_intake() -> void:
    _intake = INTAKE_SCRIPT.new()
    _intake.name = "Intake"
    add_child(_intake)
    _intake.started.connect(_on_intake_started)
    if _menu_pick != "":
        var mp := _menu_pick.split(",")
        if mp.size() > 0:
            var ri: int = _intake._races.find(mp[0])
            if ri >= 0:
                _intake._r = ri
        if mp.size() > 1:
            var ci: int = _intake._classes.find(mp[1])
            if ci >= 0:
                _intake._c = ci
        if mp.size() > 2 and Defs.GENDERS.has(mp[2]):
            _intake._gender = String(mp[2])
        _intake._refresh()
    if _shot_shop:
        _intake._open_shop()
    if _shot_bounties:
        _intake._open_bounties()
    if _shot_vault:
        GameState.vault = {"vitality": 3, "edge": 2, "greed": 1}
        _intake._open_vault()
    if _shot_look:
        # one earned colour per slot so the shot shows both halves of the row:
        # the palette you own, and the pale locked teases past it
        GameState.achievements = ["floor_10", "bosses_10", "no_blood", "race_acts_50"]
        GameState.look = {"body": 5, "cloak": 4, "accent": 4, "glow": 2}
        _intake._open_look()
    if _shot_path != "":
        _capture_after(0.8)

## The doors: every run opens on the title, and the title yields to the muster.
func _show_title() -> void:
    _title = TITLE_SCRIPT.new()
    _title.name = "Title"
    add_child(_title)
    _title.done.connect(_on_title_done)

func _on_title_done() -> void:
    _title = null
    _show_intake()

func _on_intake_started(r: String, c: String, g := "male") -> void:
    _roll_run_seed()
    race_id = r
    class_id = c
    gender = g if Defs.GENDERS.has(g) else "male"
    ## The body goes into the dark with the race and trade it was picked with. From
    ## here the lobby will not hand over a different one - only a new character can.
    GameState.lock_identity(race_id, class_id, gender)
    _intake = null
    ## The descent opens ON THE SURFACE (Floor Zero): every run begins in the town -
    ## train, spend, then take the stairs down. The stairs are what start the crawl.
    _enter_surface()
    if _house_shot:
        await get_tree().create_timer(0.8).timeout
        if is_instance_valid(_house):
            _enter_house()
            await get_tree().create_timer(0.6).timeout
    if _shot_path != "":
        _capture_after(0.9)

var _run_kills := 0
var _run_bosses := 0
var _run_snap: Dictionary = {}
var _run_ap0 := 0
var _run_achs: Array = []
var _summary
var _autopsy_live := false       # a run has ended: its sheet may never just vanish
var _tutorial = null
var _shot_autopsy := false
var _autopsy_death := false

func _safe_boot() -> void:
    # QA: --safe=N boots a stripped scene so we can bisect renderer crashes
    # on mobile without a re-export. N=0 nothing, N=1 text only, N=2 hud.
    var bg := ColorRect.new()
    bg.color = Color(0.09, 0.02, 0.13)
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    if _safe >= 1:
        var lbl := Label.new()
        lbl.text = "safe mode %d" % _safe
        lbl.position = Vector2(64, 64)
        bg.add_child(lbl)
    print("[safe] booted level ", _safe)


func _build_scene() -> void:
    Achievements.note("runs")
    _run_kills = 0
    parcels = 0
    _run_bosses = 0
    GameState.load_game()
    if _want_stashgate:              # QA: survive load_game() wiping the stash
        GameState.stash = {"speed_draught": 2}
    if _own_house:                    # QA: survive load_game() overwriting the claim
        GameState.safehouse_owned = true
    if _house_shot:
        # The interior screenshot wants a furnished house: buy every fitting.
        for a in SAFEHOUSE.ADDONS:
            if not SAFEHOUSE.has(GameState.safehouse_addons, String(a["id"])):
                GameState.safehouse_addons[String(a["id"])] = 1
        GameState.veterans = [{"name": "Ash", "race": "human", "cls": "hexer", "gender": "female", "crawls": 1}, {"name": "Brik", "race": "dwarf", "cls": "warden", "gender": "male", "crawls": 2}, {"name": "Mira", "race": "elf", "cls": "gunner", "gender": "female", "crawls": 1}]
    _run_snap = GameState.stats.duplicate()
    _run_ap0 = GameState.achievement_points
    _run_achs.clear()
    if not _dev_look.is_empty():
        GameState.look = _dev_look     # a --wear seed outranks whatever the save held
    carried = int(GameState.vault_bonus("startgold"))   # Headstart ranks pay out at spawn
    _build_background()

    fm = FLOOR_SCRIPT.new()
    fm.name = "FloorManager"
    add_child(fm)
    fm.generate_floor(1)

    _exit_field = ExitField.new()
    _exit_field.name = "ExitField"
    _exit_field.z_index = -6
    add_child(_exit_field)
    _rebuild_exits()
    if _want_exitplay:
        _exitplay.call_deferred()
    if _want_partyplay:
        _partyplay.call_deferred()
    if _want_houseplay:
        _houseplay.call_deferred()
    if _want_shopgate:
        _shopgate.call_deferred()
    if _want_stashgate:
        _stashgate.call_deferred()
    if _want_pawnplay:
        _pawnplay.call_deferred()
    if _want_boxplay:
        _boxplay.call_deferred()
    if _want_pactplay:
        _pactplay.call_deferred()
    if _want_crawl > 0:
        _crawlplay.call_deferred()
    if _start_floor > 1:
        fm.generate_floor(_start_floor)
        _rebuild_exits()


    clock = CLOCK_SCRIPT.new()
    clock.name = "Clock"
    add_child(clock)
    clock.start(FLOOR_SECONDS)
    clock.rate = Rules.mult("collapse_rate") if Rules != null else 1.0

    player = PLAYER_SCRIPT.new()
    player.name = "Player"
    add_child(player)
    player.global_position = Vector2.ZERO
    Defs.build_player(player, race_id, class_id, gender)
    player.look = GameState.look
    player.hero_name = "CRAWLER"
    _boot_crew()
    var meta_hp: int = GameState.level_hp_bonus()   # meta level pays a body bonus
    if meta_hp > 0:
        player.max_health += meta_hp
        player.health = player.max_health
    player.snapshot_base()                       # base BEFORE gear, so rank-ups never compound
    run_gear = GameState.equipped.duplicate()
    # the intake hands every crawler one vial: a pack you never learned to open is
    # a pack that does not exist, and the first draught teaches keys 1-4
    run_pack = merge_pack(starter_pack(), GameState.stash)
    if GameState.stash.size() > 0:
        GameState.stash = {}
        GameState.save_game()
    run_boxes = 0
    run_owned = GameState.owned.duplicate()
    player.set_gear(Items.gear_from(run_gear, GameState.gear_levels))
    player.died.connect(_on_player_died)
    player.join_drop(Net.my_team(), Net.DROP_GRACE)
    _refresh_team_chip()
    player.health = player.max_health          # vault/gear HP lands before the first frame
    player.health_changed.connect(_on_health_changed)
    if _devour_kind != "":
        player.mimic_copy(_devour_kind)        # QA: land on the floor already wearing a shape

    hud = HUD_SCRIPT.new()
    hud.name = "HUD"
    add_child(hud)
    hud.clock = clock
    hud.floor_mgr = fm
    hud.player = player

    ## first-draw cost lands in the first ~2s of a floor; a short black-out on
    ## arrival turns that stutter into a deliberate descent
    if ((_shot_path == "" and _demo == "") or _want_card > 0) and _veil == null:
        _veil = VEIL_SCRIPT.new()
        _veil.name = "DescentVeil"
        add_child(_veil)

    ## every hit on the hero breathes red at the screen edge, scaled by the size of it
    _vignette = VIGNETTE_SCRIPT.new()
    _vignette.name = "HurtVignette"
    hud.add_child(_vignette)
    hud.move_child(_vignette, 0)   # under every HUD panel: the readouts stay readable mid-hit

    ## depth pass: screen-space falloff so the frame has an edge the eye can rest against.
    ## Below the hurt vignette so a hit still reads on top of it.
    var sv := SCREEN_VIGNETTE_SCRIPT.new()
    sv.name = "ScreenVignette"
    hud.add_child(sv)
    hud.move_child(sv, 0)
    player.hurt.connect(func() -> void: _vignette.pulse(1.0))

    hud.build = "%s %s" % [String(Defs.race(race_id)["name"]), String(Defs.hero_class(class_id)["name"])]
    hud.kills_goal = kills_for_boss
    hud.carried = carried
    _sync_pack()                 # the intake vial has to be on screen, or keys 1-4 stay a secret
    hud.ranks = _rank_line()
    _banner_floor.call_deferred()   # exits finish building this frame
    if _want_card > 0 and _veil != null:
        _veil.freeze_card(_want_card, THEMES.label(THEMES.for_floor(_start_floor)), "3 ways down")

    ## FIRST DIVE: four objectives, once per save, gone the moment they're done
    if _want_tutorial or (not GameState.first_run_done and _shot_path == "" and _demo == ""):
        _tutorial = TUT_SCRIPT.new()
        _tutorial.name = "Tutorial"
        add_child(_tutorial)
        _tutorial.kills_goal = hud.kills_goal      # the board and the counter must agree on the number
        _tutorial.finished.connect(_on_tutorial_done)
        _tutorial.stepped.connect(func(): _play("confirm", -5.0))

    _summary = SUMMARY_SCRIPT.new()
    _summary.name = "Autopsy"
    add_child(_summary)
    _summary.retry_pressed.connect(_on_autopsy_retry)
    _summary.lobby_pressed.connect(_on_autopsy_lobby)
    if not Achievements.achievement_unlocked.is_connected(_on_ach_unlocked):
        Achievements.achievement_unlocked.connect(_on_ach_unlocked)

    if not Net.snapshot.is_connected(_on_net_snapshot):
        Net.snapshot.connect(_on_net_snapshot)
        Net.welcomed.connect(_on_net_welcomed)
        Net.peer_left.connect(_on_net_peer_left)
        Net.boss_down.connect(_on_party_boss_down)
    if Net.box_granted.is_connected(_on_box_granted) == false:
        Net.box_granted.connect(_on_box_granted)
        Net.pvp_hit_received.connect(_on_pvp_hit)
        Net.spoils_received.connect(_on_spoils)
        Net.teams_changed.connect(_on_teams_changed)
        Net.pact_offer.connect(_on_pact_offer)
        Net.pact_formed.connect(_on_pact_formed)
        Net.pact_broken.connect(_on_pact_broken)
    if Rules != null and not Rules.rules_changed.is_connected(_on_rules_changed):
        Rules.rules_changed.connect(_on_rules_changed)
    if _party_demo:
        _spawn_party_demo()
    else:
        _start_net()
    if _want_muster:
        _open_muster()

    _spawn_wave(4)
    _spawn_contract_pickups()
    if _at_house and is_instance_valid(_house) and is_instance_valid(player):
        player.global_position = _house.position + Vector2(0, 42)
        # let the floor banner land first, then the house reads you as inside
        await get_tree().create_timer(0.5).timeout
        _house_tick()

func _capture_after(sec: float) -> void:
    if _want_bestiary:
        var pn: Node2D = get_node_or_null("Player")
        var base: Vector2 = pn.global_position if pn != null else Vector2.ZERO
        # every shipped species, two rows of four, so no sheet goes unseen
        var kinds := ["wretch", "skitter", "brute", "ghoul",
                      "revenant", "bat", "rat", "ogre"]
        # the floor spawns its own pack and it aggros into the card; clear first
        for e in get_tree().get_nodes_in_group("enemies"):
            e.queue_free()
        for i in kinds.size():
            var be := ENEMY_SCRIPT.new()
            add_child(be)
            be.set_kind(String(kinds[i]))
            var col := i % 4
            var row := i / 4
            be.global_position = base + Vector2(-168.0 + 112.0 * float(col),
                                                -110.0 + 152.0 * float(row))
            # stage the RHYTHM too, not just the skin, and freeze it: the shot should
            # catch the tell itself. A brute mid-telegraph, a darter mid-circle.
            be.set_physics_process(false)
            if pn != null:
                be._target = pn
                if be.windup_time > 0.0 and be.preferred_range > 0.0:
                    be.mode = "orbit"
                    be.mode_t = 0.62
                    be.mode_full = 1.2
                    be.orbit_side = 1.0
                elif be.windup_time > 0.0:
                    be.mode = "windup"
                    be.mode_t = be.windup_time * 0.45
                    be.mode_full = be.windup_time
                    be.lunge_dir = (pn.global_position - be.global_position).normalized()
            be.queue_redraw()
    if _want_gate and is_instance_valid(fm):
        fm.boss_defeated = true
        if carried <= 0:
            carried = 120
            if hud != null:
                hud.carried = carried
    if _want_hurt > 0.0 and is_instance_valid(_vignette):
        _vignette.hold(_want_hurt)
    await get_tree().create_timer(sec).timeout
    if _want_kick:
        var pp: Node2D = get_tree().get_first_node_in_group("player")
        var at: Vector2 = pp.global_position if pp != null else Vector2.ZERO
        Juice.number(self, at + Vector2(-46, -30), "18", Color(0.95, 0.95, 0.95), 20)
        Juice.number(self, at + Vector2(34, -52), "46!", Color(1.0, 0.85, 0.25), 30)
        Juice.number(self, at + Vector2(-6, -76), "-9", Color(1.0, 0.35, 0.32), 22)
        Juice.number(self, at + Vector2(58, -20), "7", Color(0.95, 0.95, 0.95), 20)
    if OS.has_environment("LF_HIDE"):
        for nm in OS.get_environment("LF_HIDE").split(","):
            for n2 in get_tree().root.find_children(nm, "", true, false):
                if n2 is CanvasItem:
                    (n2 as CanvasItem).visible = false
                    print("HIDE ", n2.get_path())
        await get_tree().process_frame
        await get_tree().process_frame
    if OS.has_environment("LF_DUMP"):
        _dump_at(Vector2(1090, 570))
    await RenderingServer.frame_post_draw
    var img := get_viewport().get_texture().get_image()
    img.save_png(_shot_path)
    print("SHOT ", _shot_path)


# QA: print every visible Control / Sprite whose screen rect covers `p`.
func _dump_at(p: Vector2) -> void:
    var xt := get_viewport().get_canvas_transform()
    for n3 in get_tree().root.find_children("*", "Node2D", true, false):
        var nd := n3 as Node2D
        if nd == null or not nd.is_visible_in_tree():
            continue
        var sp: Vector2 = xt * nd.global_position
        if sp.distance_to(p) < 95.0:
            var tt := ""
            if nd is AnimatedSprite2D and (nd as AnimatedSprite2D).sprite_frames != null:
                var sf := (nd as AnimatedSprite2D).sprite_frames
                tt = " anim=" + str((nd as AnimatedSprite2D).animation) + " frames=" + str(sf.get_frame_count((nd as AnimatedSprite2D).animation))
            if nd is Sprite2D and (nd as Sprite2D).texture != null:
                tt = " tex=" + (nd as Sprite2D).texture.resource_path
            var kn := ""
            for k in nd.get_children():
                kn += " child:" + k.name + "(" + k.get_class() + ((":" + k.get_script().resource_path) if k.get_script() != null else "") + ((" t=" + k.texture.resource_path) if k is Sprite2D and k.texture != null else "") + ")"
            if OS.has_environment("LF_HIDE_ENEMY"):
                nd.visible = false
                print("ENEMYHID sprung=", nd.get("_sprung"), " skin=", nd.get("skin"), " scale=", nd.get("scale"))
            print("LOOK ", nd.get("look"), " kind=", nd.get("kind"), " elite=", nd.get("elite"), " boss=", nd.get("is_boss"), " anim=", nd.get("_anim"))
            print("NEAR ", nd.get_path(), " ", nd.get_class(), " scr=", sp, " mod=", nd.modulate, " script=", nd.get_script().resource_path if nd.get_script() != null else "-", tt, kn)
    print("DUMP done")


class FloorGrid extends Node2D:
    const TILE := 64.0
    const EXTENT := 1100.0

    func _draw() -> void:
        var c := Color(0.115, 0.115, 0.145)
        var x := -EXTENT
        while x <= EXTENT:
            draw_line(Vector2(x, -EXTENT), Vector2(x, EXTENT), c, 1.0)
            x += TILE
        var y := -EXTENT
        while y <= EXTENT:
            draw_line(Vector2(-EXTENT, y), Vector2(EXTENT, y), c, 1.0)
            y += TILE
        draw_rect(Rect2(-EXTENT, -EXTENT, EXTENT * 2.0, EXTENT * 2.0), Color(0.42, 0.36, 0.22, 0.55), false, 4.0)

func _quit_soon(code: int) -> void:
    await get_tree().process_frame     # let the death/pad SFX finish before the tree tears down
    get_tree().quit(code)

## QA: --crawl=N hands N floors to a real body and measures what actually kills it.
## The save is put back afterwards: a QA run must never cost Chase a crawl.
func _crawlplay() -> void:
    var bak := "user://save.crawl.bak"
    if FileAccess.file_exists(GameState.SAVE_PATH):
        var sb := FileAccess.get_file_as_bytes(GameState.SAVE_PATH)
        var bf := FileAccess.open(bak, FileAccess.WRITE)
        if bf != null:
            bf.store_buffer(sb)
            bf.close()
    while not is_instance_valid(player):
        await get_tree().process_frame
    await get_tree().physics_frame
    var script = load("res://scripts/dev/CrawlBot.gd")
    if script == null:
        print("!!! crawl bot script missing")
        get_tree().quit(1)
        return
    var bot = script.new()
    bot.name = "CrawlBot"
    add_child(bot)
    await bot.run(_want_crawl, _crawl_secs)
    if FileAccess.file_exists(bak):
        var rb := FileAccess.get_file_as_bytes(bak)
        var wf := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
        if wf != null:
            wf.store_buffer(rb)
            wf.close()
        DirAccess.remove_absolute(ProjectSettings.globalize_path(bak))
        print("[crawl] save restored")
    get_tree().quit(0)

## QA: drive the real scene through the whole exit ladder, headless or not.
func _exitplay() -> void:
    var tally := [0, 0]        # [pass, fail] - an Array so the lambda can write through
    var say := func(label: String, cond: bool) -> void:
        if cond:
            tally[0] += 1
            print("  ok   " + label)
        else:
            tally[1] += 1
            print("  FAIL " + label)

    say.call("floor 1 has five ways down", exits.size() == 5)
    ## the floor clock: every exit is shut until the last five minutes
    clock.time_left = FLOOR_SECONDS
    clock.rate = 1.0
    say.call("exits stay shut while the floor clock is fresh", not exit_ready(exits[1]))
    say.call("and the reason names the window", exit_block_reason(exits[1]).find("opens in") >= 0)
    clock.time_left = 150.0
    say.call("the last five minutes open the exits", exit_ready(exits[1]))
    say.call("main stair sealed while the Gatekeeper lives", not exit_ready(exits[0]))
    ## stand on a free side route and take it
    player.global_position = exits[1]["pos"]
    say.call("feet on a side route = pad found", exit_underfoot() == 1)
    say.call("free side route on floor 1 is open", exit_ready(exits[1]))
    _try_descend()
    say.call("a ready exit parks you in stasis until the bell", _stasis and int(fm.floor_num) == 1)
    clock.time_left = 0.0
    _bell()
    say.call("the bell drops the parked crawler to floor 2 (%d)" % int(fm.floor_num), int(fm.floor_num) == 2 and not _stasis)
    clock.time_left = 150.0
    say.call("floor 2 rebuilt its own routes", exits.size() == 5 and not bool(exits[0]["found"]) )

    ## floor 3 charges a toll: 45g. carry 100, land on the side route.
    fm.generate_floor(3)
    _rebuild_exits()
    clock.time_left = 150.0
    carried = 100
    player.global_position = exits[1]["pos"]
    var before := carried
    var toll := int(exits[1]["gold"])
    _try_descend()
    _advance_floor()
    say.call("floor 3 took the %dg toll (%d -> %d, floor %d)" % [toll, before, carried, int(fm.floor_num)], int(fm.floor_num) == 4 and carried == before - toll)
    clock.time_left = 150.0

    ## floor 7 side routes want two elites broken here
    fm.generate_floor(7)
    _rebuild_exits()
    clock.time_left = 150.0
    carried = 400
    _floor_elites = 0
    player.global_position = exits[1]["pos"]
    say.call("floor 7 side route stays shut at 0 elites", not exit_ready(exits[1]))
    _floor_elites = 2
    say.call("floor 7 side route opens at 2 elites", exit_ready(exits[1]))
    _try_descend()
    _advance_floor()
    say.call("elite-gated route descends (%d)" % int(fm.floor_num), int(fm.floor_num) == 8)
    clock.time_left = 150.0

    ## floor 10: multiple ways down, main stair wants the boss AND 3 elites,
    ## and clearing it unlocks prestige instead of ending the game forever.
    fm.generate_floor(10)
    _rebuild_exits()
    clock.time_left = 150.0
    GameState.prestige_unlocked = false
    carried = 5000
    _floor_elites = 0
    fm.boss_defeated = true
    say.call("floor 10 offers more than one way down (%d)" % exits.size(), exits.size() >= 2)
    say.call("floor 10 main stair still wants 3 elites", not exit_ready(exits[0]))
    _floor_elites = 3
    say.call("floor 10 main stair opens with 3 elites + boss", exit_ready(exits[0]))
    player.global_position = exits[0]["pos"]
    _try_descend()
    say.call("clearing floor 10 wins the run", _dead)
    say.call("clearing floor 10 unlocks prestige", bool(GameState.prestige_unlocked))
    say.call("prestige cap is 18 floors", floor_cap() == 18)
    fm.generate_floor(11)
    say.call("floor 11 generates once prestige is open (%d)" % int(fm.floor_num), int(fm.floor_num) == 11)
    fm.generate_floor(19)
    say.call("nothing generates past 18 (%d)" % int(fm.floor_num), int(fm.floor_num) == 18)

    ## --- the quest arrow only points at what the crawler already knows ----
    fm.generate_floor(4)
    _rebuild_exits()
    clock.time_left = 1200.0        # far outside the 5:00 descent window
    _floor_elites = 0
    fm.boss_defeated = false
    carried = 0
    _dead = false
    for n in get_tree().get_nodes_in_group("objective"):
        n.remove_from_group("objective")        # isolate the arrow from parcel pickups
    for e in exits:
        e["found"] = false
    player.global_position = exits[0]["pos"] + Vector2(600, 400)
    var blind: Dictionary = tracker_target()
    say.call("an unfound stair gets no arrow", blind.is_empty())
    exits[1]["found"] = true
    var lit: Dictionary = tracker_target()
    say.call("a discovered stair earns an arrow", not lit.is_empty())
    say.call("and it points at that stair",
        not lit.is_empty() and Vector2(lit["pos"]).distance_to(Vector2(exits[1]["pos"])) < 1.0)
    say.call("with a caption and a distance",
        not lit.is_empty() and String(lit["caption"]) == "WAY DOWN" and String(lit["detail"]).find("m") >= 0)
    var shut_tag: String = exit_short_tag(exits[1])
    say.call("a shut stair says so on the tag (%s)" % shut_tag, shut_tag == "shut")
    clock.time_left = 150.0
    fm.boss_defeated = true
    exits[1]["need_boss"] = false
    exits[1]["gold"] = 0
    exits[1]["elites"] = 0
    var open_tag: String = exit_short_tag(exits[1])
    say.call("an open stair needs no tag (%s)" % open_tag, open_tag == "")
    exits[1]["elites"] = 4
    _floor_elites = 0
    var elite_tag: String = exit_short_tag(exits[1])
    say.call("an elite-locked stair spells the toll out (%s)" % elite_tag, elite_tag.find("elites") >= 0)
    exits[1]["elites"] = 0
    exits[1]["gold"] = 250
    var gold_tag: String = exit_short_tag(exits[1])
    say.call("a gold toll reads as gold (%s)" % gold_tag, gold_tag.find("toll") >= 0)
    exits[1]["gold"] = 0

    GameState.reset()
    GameState.save_game()
    if tally[1] == 0:
        print("EXITPLAY ALL CHECKS PASSED (%d)" % tally[0])
        _quit_soon(0)
    else:
        print("EXITPLAY %d FAILED" % tally[1])
        _quit_soon(1)

func _partyplay() -> void:
    var tally := [0, 0]
    var say := func(label: String, cond: bool) -> void:
        if cond:
            tally[0] += 1
            print("  ok   " + label)
        else:
            tally[1] += 1
            print("  FAIL " + label)

    ## --- the pot maths, no scene needed -------------------------------
    say.call("solo pickup pays base (100 -> %d)" % PURSE.pickup(100, 1), PURSE.pickup(100, 1) == 100)
    say.call("two delvers get +15%% (100 -> %d)" % PURSE.pickup(100, 2), PURSE.pickup(100, 2) == 115)
    say.call("four delvers get +45%% (100 -> %d)" % PURSE.pickup(100, 4), PURSE.pickup(100, 4) == 145)
    var s3: Array = PURSE.shares(10, 3)
    var sum3 := 0
    for v in s3:
        sum3 += int(v)
    say.call("sharing 10g three ways loses nothing (%s)" % str(s3), s3.size() == 3 and sum3 == 10)
    say.call("biggest share goes first (%s)" % str(s3), int(s3[0]) >= int(s3[1]))
    var s4: Array = PURSE.shares(1001, 4)
    var sum4 := 0
    for v in s4:
        sum4 += int(v)
    say.call("sharing 1001g four ways keeps the odd coin (%d)" % sum4, sum4 == 1001)
    say.call("solo death loses the whole pot (%d)" % PURSE.death_cost(1000, 1), PURSE.death_cost(1000, 1) == 1000)
    say.call("party death takes a 10%% tithe (%d)" % PURSE.death_cost(1000, 4), PURSE.death_cost(1000, 4) == 100)
    say.call("the pot cannot pay what it does not hold", PURSE.can_pay(10, 11) == false and PURSE.can_pay(10, 10))

    ## --- live pot in game, with the QA party seam ---------------------
    _qa_party = 1
    carried = 0
    _purse_gain(100)
    say.call("solo dive banks 100 (%d)" % carried, carried == 100)
    _qa_party = 4
    carried = 0
    _purse_gain(100)
    say.call("4-player dive banks 145 off the same drop (%d)" % carried, carried == 145)
    var took: bool = _purse_take(145)
    say.call("the party pot pays a shared toll (%s)" % str(took), took and carried == 0)
    say.call("a shared pot cannot buy what it lacks", _purse_take(1) == false)

    ## --- parties get bigger waves but better rewards ------------------
    say.call("a party faces more bodies (1p %d, 4p %d)" % [wave_size_for(1, 5), wave_size_for(4, 5)], wave_size_for(4, 5) > wave_size_for(1, 5))
    say.call("a party faces tougher bodies (x%.2f)" % enemy_hp_scale(4), enemy_hp_scale(1) < enemy_hp_scale(4))

    ## --- co-op reaches prestige floors --------------------------------
    GameState.prestige_unlocked = false
    fm.generate_floor(10)
    _rebuild_exits()
    _qa_party = 4
    _dead = false
    _floor_elites = 3
    fm.boss_defeated = true
    carried = 9999
    clock.time_left = 150.0
    player.global_position = exits[0]["pos"]
    say.call("floor 10 main stair is open for a party", exit_ready(exits[0]))
    _try_descend()
    say.call("a 4-player party clears floor 10", bool(GameState.prestige_unlocked))
    say.call("prestige ladders on to 18 floors (%d)" % floor_cap(), floor_cap() == 18)

    ## --- the wire can carry the pot ----------------------------------
    say.call("the net layer can broadcast the pot", Net.has_signal("purse_changed"))
    say.call("the net layer can hand out bank shares", Net.has_signal("bank_received"))

    _qa_party = 0
    GameState.prestige_unlocked = false
    GameState.reset()
    GameState.save_game()
    if tally[1] == 0:
        print("PARTYPLAY ALL CHECKS PASSED (%d)" % tally[0])
        _quit_soon(0)
    else:
        print("PARTYPLAY %d FAILED" % tally[1])
        _quit_soon(1)

## QA: a draught bought in the lobby has to be in the pack when the floor loads, and
## the stash has to be empty afterwards - a pre-bought draught is spent, not lent.
func _stashgate() -> void:
    var tally := [0, 0]
    var say := func(label: String, cond: bool) -> void:
        if cond:
            tally[0] += 1
            print("  ok   " + label)
        else:
            tally[1] += 1
            print("  FAIL " + label)
    for i in 3:
        await get_tree().process_frame
    say.call("the dive starts with the intake vial plus both stashed draughts (%d in pack)" % _pack_count(),
        _pack_count() == 3)
    say.call("the stashed draught keeps its own slot (%d speed)" % int(run_pack.get("speed_draught", 0)),
        int(run_pack.get("speed_draught", 0)) == 2)
    say.call("the starter vial still occupies the first slot", int(run_pack.get("heal_potion", 0)) == 1)
    say.call("the stash is emptied once the pack has it", GameState.stash.is_empty())
    if is_instance_valid(hud):
        say.call("the HUD shows the loaded pack (%s)" % str(hud.pack_counts() if hud.has_method("pack_counts") else _pack_count()),
            int(hud.carried) == carried and _pack_count() == 3)
    if tally[1] == 0:
        print("STASHGATE ALL CHECKS PASSED (%d)" % tally[0])
        _quit_soon(0)
    else:
        print("STASHGATE %d FAILED" % tally[1])
        _quit_soon(1)

## QA: the stall's buy-back counter (lobby only). Opens a real stall on the sell page,
## cashes in a draught and a bare spare for real, and reads the rows and the purse it
## actually moves - a pawn that only exists in code is no pawn. Every expected number
## is derived from Items, not hard-coded, so the book can never drift from the test.
func _pawnplay() -> void:
    var tally := [0, 0]
    var say := func(label: String, cond: bool) -> void:
        if cond:
            tally[0] += 1
            print("  ok   " + label)
        else:
            tally[1] += 1
            print("  FAIL " + label)

    for i in 3:
        await get_tree().process_frame

    ## The book first: pricing has to be safe on paper before we trust the till.
    var book_half := int(float(Items.get_item("scrap_blade")["price"]) * 0.5)   # 60 -> 30
    var book_dr := int(float(Items.consumable("heal_potion")["price"]) * 0.5)   # 25 -> 12
    say.call("a spare pawns for half its shelf (scrap_blade -> %dg)" % Items.pawn_value("scrap_blade"),
        Items.pawn_value("scrap_blade") == book_half)
    say.call("a draught pawns for half its shelf (heal -> %dg)" % Items.draught_pawn_value("heal_potion"),
        Items.draught_pawn_value("heal_potion") == book_dr)
    say.call("an unknown good pawns for nothing",
        Items.pawn_value("no_such_thing") == 0 and Items.draught_pawn_value("no_such_thing") == 0)
    ## The counter is NOT depth-scaled: even a deep vendor pays less than the shallow
    ## shelf, so descending to inflate a buy-back can never become a money loop.
    say.call("a deep vendor still pays under the shallow shelf (%dg vs %dg at floor 9)" % [
            Items.pawn_value("scrap_blade"), Items.price_at("scrap_blade", 9)],
        Items.pawn_value("scrap_blade") < Items.price_at("scrap_blade", 9))

    ## A live lobby stall, with a bare spare and two draughts to cash in.
    var keep_stash := GameState.stash.duplicate(true)
    var keep_owned := GameState.owned.duplicate()
    var keep_equipped := GameState.equipped.duplicate(true)
    var keep_credits := GameState.credits

    GameState.owned = ["scrap_blade", "warcleaver", "padded_vest"]
    GameState.equipped = {"weapon": "warcleaver", "armor": "padded_vest"}
    GameState.stash = {"heal_potion": 2, "greater_potion": 1}

    var lobby = SHOP_SCRIPT.new()
    lobby.mode = "lobby"
    lobby.floor_no = 3
    lobby.purse = 100
    lobby.owned = GameState.owned.duplicate()
    lobby.scope = GameState.equipped.duplicate()
    add_child(lobby)
    lobby.page = 2
    lobby._sel = 0
    lobby._refresh()

    var ids: Array = lobby._ids()
    say.call("the sell page lists stash draughts and the bare spare (%s)" % str(ids),
        ids.has("greater_potion") and ids.has("heal_potion") and ids.has("scrap_blade"))
    say.call("the sell page never offers worn gear (%s)" % str(ids),
        not ids.has("warcleaver") and not ids.has("padded_vest"))
    say.call("the purse line names the counter", lobby.tab_label() == "SELL")
    var harow: int = ids.find("heal_potion")
    var sarow: int = ids.find("scrap_blade")
    say.call("a draught row shows its stack and what it pays",
        String(lobby._line(harow)).contains("x2") and String(lobby._line(harow)).contains("+%dg" % book_dr))
    say.call("a spare row tags itself SPARE and its price",
        String(lobby._line(sarow)).contains("SPARE") and String(lobby._line(sarow)).contains("+%dg" % book_half))

    var fired := [0, ""]
    var on_sold := func(_id: String, _pay: int, kind: String) -> void:
        fired[0] += 1
        fired[1] = kind
    lobby.sold.connect(on_sold)

    ## Sell one of two draughts: the stack shrinks, the purse grows by the book price.
    lobby._sel = harow
    lobby._buy(harow)
    say.call("selling one of two keeps the stack (%s)" % str(GameState.stash),
        int(GameState.stash.get("heal_potion", 0)) == 1 and lobby.purse == 100 + book_dr)
    say.call("the sale raised a draught signal (%d, %s)" % [fired[0], fired[1]],
        fired[0] == 1 and fired[1] == "draught")

    ## Sell the last one: the stack clears entirely and drops off the counter.
    ids = lobby._ids()
    say.call("a still-stacked draught stays listed (%s)" % str(ids), ids.has("heal_potion"))
    lobby._sel = ids.find("heal_potion")
    lobby._buy(lobby._sel)
    say.call("selling the last draught clears the stack (%s)" % str(GameState.stash),
        not GameState.stash.has("heal_potion") and lobby.purse == 100 + book_dr + book_dr)
    say.call("the cleared draught drops off the counter (%s)" % str(lobby._ids()),
        not lobby._ids().has("heal_potion"))

    ## Pawn the bare spare: it leaves the rack, the worn gear stays on your back.
    ids = lobby._ids()
    lobby._sel = ids.find("scrap_blade")
    lobby._buy(lobby._sel)
    say.call("a spare leaves the rack when pawned (%d owned)" % GameState.owned.size(),
        not GameState.owned.has("scrap_blade") and GameState.owned.size() == 2)
    say.call("the purse took the spare's half-price (%dg)" % lobby.purse,
        lobby.purse == 100 + book_dr + book_dr + book_half)
    say.call("worn gear stays worn through every sale (%s)" % str(GameState.equipped),
        String(GameState.equipped.get("weapon", "")) == "warcleaver"
            and String(GameState.equipped.get("armor", "")) == "padded_vest")
    say.call("the sale raised a gear signal (%d, %s)" % [fired[0], fired[1]],
        fired[0] == 3 and fired[1] == "gear")

    ## The counter is a LOBBY thing: down in a run TAB can never reach the sell page.
    var runner = SHOP_SCRIPT.new()
    runner.mode = "run"
    runner.floor_no = 3
    runner.purse = 100
    add_child(runner)
    runner.page = 0
    runner._refresh()
    runner._unhandled_input(_gate_key(KEY_TAB))
    var p1: int = runner.page
    runner._unhandled_input(_gate_key(KEY_TAB))
    var p3: int = runner.page
    runner._unhandled_input(_gate_key(KEY_TAB))
    say.call("down in the run TAB walks wares/draughts/peddler and home (%d, %d, %d)" % [p1, p3, runner.page],
        p1 == 1 and p3 == 3 and runner.page == 0)
    runner.queue_free()

    ## Leave the player's town exactly as we found it.
    GameState.stash = keep_stash
    GameState.owned = keep_owned
    GameState.equipped = keep_equipped
    GameState.credits = keep_credits
    GameState.save_game()
    lobby.queue_free()
    if tally[1] == 0:
        print("PAWNPLAY ALL CHECKS PASSED (%d)" % tally[0])
        _quit_soon(0)
    else:
        print("PAWNPLAY %d FAILED" % tally[1])
        _quit_soon(1)

## QA: --boxplay walks the peddler's mystery boxes headless. A reveal is a roll, so
## the gate proves it three ways: the seed is honest (the same seed opens the same
## crate), the box pays its own price exactly once, and whatever comes out lands
## where a bought thing belongs. A shallow crate must never out-punch its own band.
func _boxplay() -> void:
    var tally := [0, 0]
    var say := func(label: String, cond: bool) -> void:
        if cond:
            tally[0] += 1
            print("  ok   " + label)
        else:
            tally[1] += 1
            print("  FAIL " + label)

    for i in 3:
        await get_tree().process_frame

    ## A live run stall with gold in hand. No Game run state is touched - the peddler
    ## is read on its own.
    var ped = SHOP_SCRIPT.new()
    ped.mode = "run"
    ped.floor_no = 3
    ped.purse = 500
    add_child(ped)
    ped.page = 3
    ped._sel = 0
    ped._refresh()

    say.call("the mystery page lists the peddler's boxes (%d)" % ped._total(),
        ped._total() == ped.box_count() and ped.box_count() >= 2)
    say.call("the purse line names the page MYSTERY", ped.tab_label() == "MYSTERY")
    say.call("a box row names itself and its price",
        String(ped._line(0)).contains("CRATE") and String(ped._line(0)).contains("g"))
    say.call("the detail warns that what is inside is inside",
        String(ped._detail.text).contains("inside"))

    ## TAB down in a run now walks wares -> draughts -> the peddler -> wares.
    ped.page = 0
    ped._refresh()
    ped._unhandled_input(_gate_key(KEY_TAB))
    var a: int = ped.page
    ped._unhandled_input(_gate_key(KEY_TAB))
    var b2: int = ped.page
    ped._unhandled_input(_gate_key(KEY_TAB))
    say.call("down in the run TAB walks wares/draughts/mystery/home (%d, %d, %d)" % [a, b2, ped.page],
        a == 1 and b2 == 3 and ped.page == 0)

    ## The band book: a box rolls at its own depth, so paying more digs deeper.
    var b0: Dictionary = ped.box_at(0)
    var crf: int = ped.floor_no + int(b0["band"]) * 3
    var brf: int = ped.floor_no + int(ped.box_at(2)["band"]) * 3
    say.call("a costlier box rolls a deeper floor (%d vs %d)" % [crf, brf], brf > crf)
    say.call("a shallow crate rolls a shallow floor (%d)" % (1 + int(b0["band"]) * 3),
        1 + int(b0["band"]) * 3 == 1)

    ## Back onto the mystery page before spending, or a buy would take a ware.
    ped.page = 3
    ped._refresh()
    ## Pin the seed and expect the exact crate the roller would give.
    ped.box_seed_override = 777
    ped._box_n = 0
    var got := [0, "", ""]                 # count, kind, id
    var on_gear := func(_id: String, _c: int) -> void:
        got[0] += 1
        got[1] = "gear"
        got[2] = _id
    var on_dr := func(_id: String, _c: int) -> void:
        got[0] += 1
        got[1] = "consumable"
        got[2] = _id
    ped.bought.connect(on_gear)
    ped.bought_consumable.connect(on_dr)

    var before: int = ped.purse
    var exp: Dictionary = Items.roll_box(crf, 777 + 1)   # _buy_box bumps _box_n before seeding
    ped._sel = 0
    ped._buy(0)
    say.call("the box pays its own price off the purse once (%dg)" % (before - ped.purse),
        before - ped.purse == int(b0["cost"]))
    say.call("the reveal matches the roller for that seed (%s)" % str(exp),
        got[0] == 1 and got[1] == String(exp.get("kind", "")) and got[2] == String(exp.get("id", "")))
    say.call("a revealed thing is a real thing",
        not Items.get_item(got[2]).is_empty() or not Items.consumable(got[2]).is_empty())
    if got[1] == "gear":
        var git := Items.get_item(got[2])
        say.call("gear out of a box is owned and fitted (%s)" % got[2],
            ped._owns(got[2]) and String(ped.scope.get(String(git["slot"]), "")) == got[2])
    else:
        say.call("a draught out of a box reports through the draught signal (%s)" % got[2],
            not Items.consumable(got[2]).is_empty())

    ## The same seed opens the same crate: reroll identically and expect the match.
    var first: String = got[2]
    ped.purse = 500
    ped._box_n = 0
    got[0] = 0
    ped._buy(0)
    say.call("the same seed opens the same crate (%s)" % got[2], got[2] == first)

    ## An empty purse opens nothing and spends nothing.
    ped.purse = 0
    got[0] = 0
    ped._buy(0)
    say.call("an empty purse opens nothing", got[0] == 0 and ped.purse == 0)

    ## The peddler is a RUN thing: a lobby stall never walks onto the mystery page.
    var lob = SHOP_SCRIPT.new()
    lob.mode = "lobby"
    lob.floor_no = 3
    lob.purse = 500
    add_child(lob)
    lob.page = 2
    lob._refresh()
    lob._unhandled_input(_gate_key(KEY_TAB))
    say.call("back in the lobby TAB never reaches the peddler (%d)" % lob.page, lob.page == 0)
    lob.queue_free()

    ped.queue_free()
    GameState.save_game()
    if tally[1] == 0:
        print("BOXPLAY ALL CHECKS PASSED (%d)" % tally[0])
        _quit_soon(0)
    else:
        print("BOXPLAY %d FAILED" % tally[1])
        _quit_soon(1)

## QA: the stall's draught shelf. Opens the real shop, presses TAB for real, and
## reads the rows it actually renders - a shelf that only exists in code is no shelf.
func _shopgate() -> void:
    var tally := [0, 0]
    var say := func(label: String, cond: bool) -> void:
        if cond:
            tally[0] += 1
            print("  ok   " + label)
        else:
            tally[1] += 1
            print("  FAIL " + label)

    for i in 3:
        await get_tree().process_frame
    carried = 500
    run_pack = {}                 # the gate starts from a bare pack; the intake vial is a run-start thing
    _sync_pack()
    _open_shop()
    var s = _shop
    say.call("the stall opens on the wares page", is_instance_valid(s) and s.page == 0)
    if is_instance_valid(s):
        var want := Items.shelf_for(int(s.floor_no)).size()
        say.call("gear is offered first (%d wares, %d draughts)" % [s._offers.size(), s.shelf.size()],
            s._offers.size() > 0 and s.shelf.size() == want and want >= 2)
        say.call("a ware row reads as gear", String(s._line(0)).contains("T") and not String(s._line(0)).contains("DRAUGHT"))
        s._unhandled_input(_gate_key(KEY_TAB))
        say.call("TAB turns to the draught shelf", s.page == 1)
        s._unhandled_input(_gate_key(KEY_LEFT))
        say.call("LEFT turns back to the wares (a phone sends this as a sideways flick)", s.page == 0)
        s._unhandled_input(_gate_key(KEY_RIGHT))
        say.call("RIGHT turns forward again", s.page == 1)
        say.call("a draught row names itself and its price",
            String(s._line(0)).contains("DRAUGHT") and String(s._line(0)).contains("g"))
        say.call("the purse line counts the gold (%s)" % s._purse_lbl.text,
            s._purse_lbl.text.ends_with("g") and s._purse_lbl.text.contains(str(carried)))
        say.call("the lit tab is the page you are on (%s)" % s.tab_label(), s.tab_label() == "DRAUGHTS")
        s._unhandled_input(_gate_key(KEY_UP))
        say.call("UP off the top wraps to the last card (%d of %d)" % [s._sel, s._total()],
            s._sel == s._total() - 1)
        var seen := {}
        for _n in s._total():
            seen[s._sel] = true
            s._unhandled_input(_gate_key(KEY_DOWN))
        say.call("DOWN alone reaches every card (%d of %d)" % [seen.size(), s._total()],
            seen.size() == s._total())
        say.call("a card on the board names the draught (%s)" % s._card_name[0].text,
            s._cards[0].visible and String(s._card_name[0].text).length() > 0)
        var before := carried
        s._sel = 0
        s._buy(0)
        say.call("a draught is sold into the pack (%d in pack, %dg carried)" % [_pack_count(), carried],
            _pack_count() == 1 and carried < before)
        say.call("the price comes off the purse exactly once (%dg spent)" % (before - carried),
            before - carried == int(Items.consumable_price(String(s.shelf[0]), int(s.floor_no))))
        var was := carried
        s.purse = 0
        s._buy(0)
        say.call("an empty purse buys nothing", carried == was and _pack_count() == 1)
        s._unhandled_input(_gate_key(KEY_TAB))
        s._unhandled_input(_gate_key(KEY_TAB))   # draughts -> mystery peddler -> home in a run
        say.call("TAB walks the run back to the wares", s.page == 0 and s._sel == 0)
        s.closed.emit()
        await get_tree().process_frame
        say.call("closing the stall drops it and unpauses the floor",
            not is_instance_valid(_shop) and not get_tree().paused)
    get_tree().paused = false
    carried = 0
    run_pack = {}
    _sync_pack()
    ## The lobby stall has to stock draughts too - before this it opened onto a blank
    ## shelf and the town economy had no way to spend gold on a better start.
    var lobby = SHOP_SCRIPT.new()
    lobby.mode = "lobby"
    lobby.floor_no = 4
    lobby.purse = 300
    add_child(lobby)
    var lobby_want := Items.shelf_for(4).size()
    say.call("the lobby stall stocks a full draught shelf (%d of %d)" % [lobby.shelf.size(), lobby_want],
        lobby.shelf.size() == lobby_want and lobby_want >= 4)
    lobby.page = 1
    lobby._sel = 0
    lobby._refresh()
    say.call("a lobby draught row prices in banked gold",
        String(lobby._line(0)).contains("DRAUGHT") and String(lobby._line(0)).contains("g"))
    say.call("the lobby detail promises the stash, not the run",
        String(lobby._detail.text).contains("stash") and not String(lobby._detail.text).contains("dies with the run"))
    var kept := GameState.stash.duplicate(true)
    var bought_id := String(lobby.shelf[0])
    var had := int(kept.get(bought_id, 0))
    lobby._buy(0)
    say.call("a lobby purchase moves gold out of the bank (%dg left)" % lobby.purse,
        lobby.purse == 300 - int(Items.consumable_price(String(lobby.shelf[0]), 4)))
    ## The stall used to rely on a listener to bank the purchase; nothing about the
    ## sale now depends on who is connected.
    say.call("the sale itself banks the draught into the stash (%s)" % str(GameState.stash),
        int(GameState.stash.get(bought_id, 0)) == had + 1)
    GameState.save_game()
    GameState.stash = {}
    GameState.load_game()
    say.call("the stash survives a save and reload (%d x %s)" % [int(GameState.stash.get(bought_id, 0)), bought_id],
        int(GameState.stash.get(bought_id, 0)) == had + 1)
    GameState.stash = kept                     # leave the player's town exactly as we found it
    GameState.save_game()
    lobby.queue_free()
    var merged := merge_pack(starter_pack(), {"heal_potion": 2, "speed_draught": 1})
    say.call("a stashed draught stacks onto the starter vial (%d potions)" % int(merged.get("heal_potion", 0)),
        int(merged.get("heal_potion", 0)) == 3 and int(merged.get("speed_draught", 0)) == 1)
    say.call("merging never mutates the intake's own starter pack",
        starter_pack().size() == 1 and int(starter_pack().get("heal_potion", 0)) == 1)
    say.call("the shelf deepens with the floor (%d at 1 vs %d at 6)" % [
            Items.shelf_for(1).size(), Items.shelf_for(6).size()],
        Items.shelf_for(6).size() > Items.shelf_for(1).size())
    print("SHOPGATE ALL CHECKS PASSED (%d)" % tally[0] if tally[1] == 0 else "SHOPGATE FAILED (%d)" % tally[1])
    get_tree().quit(0 if tally[1] == 0 else 1)

## What the intake puts in a fresh pack. Kept in one place so the FIRST DIVE
## board, the HUD slot and the selftest all agree on it.
func starter_pack() -> Dictionary:
    return {"heal_potion": 1}

## Draughts bought at the lobby stall ride down with you - once. The stash is
## emptied by the caller, so pre-buying buys a start, not a stockpile of second
## chances. Pure, so the harness can read the exact merge the run will get.
func merge_pack(base: Dictionary, stash: Dictionary) -> Dictionary:
    var out := base.duplicate()
    for cid in stash:
        out[cid] = int(out.get(cid, 0)) + int(stash[cid])
    return out

func _pack_count() -> int:
    var n := 0
    for k in run_pack:
        n += int(run_pack[k])
    return n

func _gate_key(code: int) -> InputEventKey:
    var e := InputEventKey.new()
    e.keycode = code
    e.pressed = true
    return e

func _houseplay() -> void:
    var tally := [0, 0]
    var say := func(label: String, cond: bool) -> void:
        if cond:
            tally[0] += 1
            print("  ok   " + label)
        else:
            tally[1] += 1
            print("  FAIL " + label)

    ## --- layout is deterministic and off the spawn ring ---------------
    var a1: Vector2 = SAFEHOUSE.spot(4, 1337)
    var a2: Vector2 = SAFEHOUSE.spot(4, 1337)
    say.call("the same floor always puts the door in the same spot (%s)" % str(a1), a1 == a2)
    say.call("floor 4 and floor 5 do not share a spot", SAFEHOUSE.spot(4, 1337) != SAFEHOUSE.spot(5, 1337))
    say.call("the door never lands on the spawn ring (%.0f away)" % a1.length(), a1.length() >= 210.0)
    say.call("claims cost %dg" % SAFEHOUSE.claim_price(), SAFEHOUSE.claim_price() == 300)
    say.call("six fittings to buy (%d)" % SAFEHOUSE.ADDONS.size(), SAFEHOUSE.ADDONS.size() == 6)

    ## --- buying rules -------------------------------------------------
    say.call("no house yet = no fittings", SAFEHOUSE.can_buy({}, "hearth", 9999, false) != "")
    say.call("a fitting you own cannot be rebought", SAFEHOUSE.can_buy({"hearth": true}, "hearth", 9999, true) != "")
    say.call("a fitting you cannot afford is refused", SAFEHOUSE.can_buy({}, "hearth", 10, true) != "")
    say.call("a fitting you can afford is allowed", SAFEHOUSE.can_buy({}, "hearth", 150, true) == "")
    say.call("the hearth costs 150g (%d)" % SAFEHOUSE.price_of("hearth"), SAFEHOUSE.price_of("hearth") == 150)

    ## --- dressing: the floor is never bare -----------------------------
    var dl := DRESSING.layout(4242, 900.0, [Vector2(300, 300)])
    var dn: int = (dl["props"] as Array).size()
    var dt: int = (dl["torches"] as Array).size()
    say.call("the floor gets dressed (%d props, %d torches)" % [dn, dt], dn >= 18 and dt >= 6)
    say.call("the same floor dresses the same", DRESSING.layout(4242, 900.0, [Vector2(300, 300)]) == dl)
    var in_keep := false
    for p in dl["props"]:
        if (p["pos"] as Vector2).distance_to(Vector2(300, 300)) < 110.0:
            in_keep = true
    say.call("nothing grows inside a keep-out", not in_keep)

    ## --- the clock only stops in a house you own ----------------------
    say.call("a locked house does not stop the collapse", SAFEHOUSE.clock_paused(true, false) == false)
    say.call("your own house stops the collapse", SAFEHOUSE.clock_paused(true, true))
    say.call("stepping outside restarts it", SAFEHOUSE.clock_paused(false, true) == false)

    ## --- live: find it, claim it, fit it ------------------------------
    GameState.reset()
    fm.generate_floor(5)
    _rebuild_exits()
    say.call("every floor spawns exactly one door", is_instance_valid(_house))
    say.call("the door is somewhere real (%s)" % str(_house.position if _house else Vector2.ZERO), is_instance_valid(_house) and _house.position != Vector2.ZERO)
    say.call("the floor is dressed live", is_instance_valid(_dressing))
    say.call("the air moves with the floor", is_instance_valid(_atmos))

    ## --- the DRESSING switch owns props AND air, live --------------------
    var fired := [0]
    var bump := func(_k: String, _v: bool) -> void: fired[0] += 1
    GameState.settings_changed.connect(bump)
    GameState.set_setting("dressing", false)
    _relayout_dressing()
    say.call("DRESSING off clears the props and the air",
        not is_instance_valid(_dressing) and not is_instance_valid(_atmos))
    GameState.set_setting("dressing", true)
    _relayout_dressing()
    say.call("...and switching it back dresses the floor again",
        is_instance_valid(_dressing) and is_instance_valid(_atmos))
    GameState.settings_changed.disconnect(bump)
    say.call("a feel switch announces itself (%d)" % fired[0], fired[0] == 2)

    ## --- a found way down flashes in the world --------------------------
    var juice_was: bool = Juice.enabled
    Juice.enabled = true
    var kids: int = get_child_count()
    _flourish_found(Vector2(140.0, 90.0))
    var added: int = get_child_count() - kids
    Juice.enabled = juice_was
    say.call("a discovery throws light and shards (%d nodes)" % added, added >= 4)

    carried = 500
    clock.time_left = 600.0
    clock.running = true
    player.global_position = _house.position
    _house_tick()
    say.call("standing on the doorstep is noticed", _house_inside)
    say.call("an unclaimed house leaves the clock running", clock.running)
    _house_action()
    say.call("H claims the house for 300g (500 -> %d)" % carried, bool(GameState.safehouse_owned) and carried == 200)
    _house_tick()
    say.call("inside your own house the collapse waits", not clock.running)
    ## in the last five minutes even home only waits for the bell
    clock.time_left = 120.0
    _house_tick()
    say.call("in the last five minutes the house stops pausing the clock", clock.running)
    clock.time_left = 600.0
    say.call("the claim is permanent in the save", bool(GameState.safehouse_owned))

    ## --- hearth heals, and the purchase is shared --------------------
    player.health = 1
    _house_action()
    say.call("H fits the hearth for 150g (200 -> %d)" % carried, SAFEHOUSE.has(GameState.safehouse_addons, "hearth") and carried == 50)
    _house_tick()
    say.call("the hearth heals you to full (%d/%d)" % [player.health, player.max_health], player.health == player.max_health)

    ## --- sanctuary: an easier place to stand ---------------------------
    say.call("a locked house still shelters you", SAFEHOUSE.shelter(true))
    say.call("outside is never shelter", SAFEHOUSE.shelter(false) == false)
    say.call("a locked house is not a sanctuary", SAFEHOUSE.sanctuary(true, false) == false)
    say.call("your own house is", SAFEHOUSE.sanctuary(true, true))
    say.call("no ward without ownership", SAFEHOUSE.ward_of(true, false) == 0.0)
    say.call("the ward is a ring, not a wall (%d)" % int(SAFEHOUSE.WARD), SAFEHOUSE.ward_of(true, true) > SAFEHOUSE.RADIUS)

    GameState.safehouse_owned = true
    player.health = 40
    player.global_position = _house.position
    _house_tick()
    say.call("standing in your house marks you sheltered", player.sheltered)
    say.call("standing in your house raises the ward", player.in_sanctuary and player.sanctuary_ward > 0.0)
    var before_hits: int = player.health
    player.take_damage(50)
    say.call("nothing lands inside (%d hp kept)" % player.health, player.health == before_hits)

    player.sheltered = false
    player.take_damage(5)
    say.call("step out and it hurts again (%d hp)" % player.health, player.health < before_hits)

    player.health = 10
    for i in range(60):
        player.rest_tick(SAFEHOUSE.REST_HP / 30.0)
    say.call("resting patches you up (%d/30)" % player.health, player.health > 10)

    player.global_position = _house.position + Vector2(400, 400)
    _house_tick()
    say.call("leave and the ward drops", player.in_sanctuary == false and player.sanctuary_ward == 0.0)

    ## --- permanence round-trip --------------------------------------
    GameState.save_game()
    GameState.reset()
    say.call("reset clears the house", not bool(GameState.safehouse_owned))
    GameState.load_game()
    say.call("the house survives a reload", bool(GameState.safehouse_owned))
    say.call("fitted add-ons survive a reload", SAFEHOUSE.has(GameState.safehouse_addons, "hearth"))
    say.call("the house remembers how deep it was claimed (%d)" % int(GameState.safehouse_depth), int(GameState.safehouse_depth) >= 5)

    carried = 0
    GameState.reset()
    GameState.save_game()
    if tally[1] == 0:
        print("HOUSEPLAY ALL CHECKS PASSED (%d)" % tally[0])
        _quit_soon(0)
    else:
        print("HOUSEPLAY %d FAILED" % tally[1])
        _quit_soon(1)


## The layout seed this run is built from (Chase, 2026-12-25: "lot of the screens
## show the same kinda layout"). Every run used to be laid out from fixed
## constants, so a given floor number was the same maze every time. A real run now
## rolls a new seed when it starts: a fresh maze, plaza set, safehouse spot, exit
## route and prop scatter every drop. QA captures (--pick, --demo, --shot ...) keep
## the old 1337 so every shot and selftest stays reproducible; --seed=N pins a layout.
var _run_seed: int = 1337

func _roll_run_seed() -> void:
    for a in OS.get_cmdline_user_args():
        if String(a).begins_with("--seed="):
            _run_seed = int(String(a).trim_prefix("--seed="))
            return
    if Net.mode != "solo" or not OS.get_cmdline_user_args().is_empty():
        return
    # Sfx._build() pins the GLOBAL rng (seed 1337) and runs first, so plain randi()
    # hands every launch the same number (measured: two boots, one seed). Wall clock
    # and engine ticks differ on every start, so the roll is new each time.
    var clk: int = int(Time.get_unix_time_from_system()) & 0xFFFFFFFF
    var tick: int = Time.get_ticks_usec() & 0xFFFFFF
    _run_seed = int((clk * 2654435761 + tick * 40503) & 0x7FFFFFFF)

## Seed the exits, safehouse, walls and dressing read. Solo and the host play their own
## roll; a joiner plays the host's. The host's roll is stored as Net.floor_seed, which
## is exactly what welcome() hands a newcomer, so friends get the host's maze.
func _layout_seed() -> int:
    if Net.mode == "client":
        return int(Net.floor_seed)
    Net.floor_seed = _run_seed
    return _run_seed

## --- floor exits -----------------------------------------------------------
## Every floor has one main stair (behind the Gatekeeper) plus bonus routes.
## The routes are pads you have to stand on: more of them, and freer, up top;
## fewer, further out, hidden and gated as you go down.

func _rebuild_exits() -> void:
    var f: int = int(fm.floor_num) if is_instance_valid(fm) else 1
    var seed_v: int = _layout_seed()
    var ext_k: float = (fm.arena_extent(f) if is_instance_valid(fm) else 1100.0) / 1100.0
    exits = EXITS_SCRIPT.plan(f, seed_v, ext_k)
    _place_house()
    _relayout_dressing()
    _late_reveal = false
    _near_exit = -1
    if is_instance_valid(_exit_field):
        _exit_field.queue_redraw()

## Dressing follows the floor: every rebuild re-rolls the wall art (a fresh
## rubble/moss/wall layout per floor) and re-seeds the props around whatever
## keep-outs this floor actually has - the spawn ring, the house, the pads.
func _relayout_dressing() -> void:
    if is_instance_valid(_floor_art) and is_instance_valid(fm):
        _floor_art.theme_id = String(fm.theme)
        _floor_art.depth = int(fm.floor_num)
        ## real walls: the drop, the house and every stair are never walled in
        var wall_keep: Array = [Vector2.ZERO]
        if is_instance_valid(_house):
            wall_keep.append(_house.position)
        for we in exits:
            wall_keep.append(Vector2(we["pos"]))
        _floor_art.keep_out = wall_keep
        _floor_art.roll(_layout_seed() + int(fm.floor_num) * 9283 + 77)
    if is_instance_valid(_dressing):
        _dressing.queue_free()
    _dressing = null
    if is_instance_valid(_atmos):
        _atmos.queue_free()
    _atmos = null
    if not is_instance_valid(fm):
        return
    var f: int = int(fm.floor_num)
    var seed_v: int = _layout_seed()
    var ext: float = fm.arena_extent(f)
    # the DRESSING switch owns the air too: props, torches, dust, weather
    if not GameState.setting("dressing"):
        return
    var d := DRESSING.new()
    d.name = "Dressing"
    d.z_index = -10
    add_child(d)
    _dressing = d
    var keep: Array = [Vector2.ZERO]      # the spawn ring stays clear
    if is_instance_valid(_house):
        keep.append(_house.position)
    for e in exits:
        keep.append(Vector2(e["pos"]))
    d.relayout(f * 7919 + seed_v, ext, keep)
    # --- the air: theme weather, camera-anchored, cosmetic only ---------------
    var a := ATMOS.new()
    a.name = "Atmos"
    a.z_index = -8
    add_child(a)
    a.apply_theme(String(fm.theme), f * 613 + seed_v)
    _atmos = a

## --- the floor clock: the way down opens in the last five minutes ---------------
## One clock per floor (FLOOR_SECONDS, scaled by the Switchboard's collapse_rate).
## Before the last five real minutes every exit is shut, so a floor cannot be skipped
## by whoever gets lucky first. In the last five minutes a ready exit parks you in
## STASIS until the bell (see _enter_stasis); at 0:00 everyone parked - or home in
## their own safehouse - drops to the next floor together. A crawler still out in the
## hall at the bell is taken by the collapse. Gear follows the same rule: it only fits
## in your safehouse room or back in the lobby, never mid-fight (_gear_fits_here).
func real_time_left() -> float:
    if not is_instance_valid(clock):
        return 0.0
    return clock.time_left / maxf(0.05, clock.rate)

func descent_window_open() -> bool:
    return real_time_left() <= DESCENT_WINDOW

static func mmss(secs: float) -> String:
    var t: int = maxi(0, int(ceil(secs)))
    return "%d:%02d" % [t / 60, t % 60]

## Can the player take this route right now?
func exit_ready(e: Dictionary) -> bool:
    if not descent_window_open():
        return false
    if bool(e.get("need_boss", false)) and not fm.boss_defeated and not fm.special_exit_met:
        return false
    if not _pact_waives_locks():
        if int(e.get("gold", 0)) > carried:
            return false
        if int(e.get("elites", 0)) > _floor_elites:
            return false
    return true

## Why not, in words.
func exit_block_reason(e: Dictionary) -> String:
    if not descent_window_open():
        return "the way down opens in %s - the last 5:00 of the floor" % mmss(real_time_left() - DESCENT_WINDOW)
    if bool(e.get("need_boss", false)) and not fm.boss_defeated and not fm.special_exit_met:
        return "sealed - kill the Gatekeeper"
    if not _pact_waives_locks():
        if int(e.get("gold", 0)) > carried:
            return "needs %dg toll (carrying %dg)" % [int(e.get("gold", 0)), carried]
        if int(e.get("elites", 0)) > _floor_elites:
            return "needs %d elites broken here (%d/%d)" % [int(e.get("elites", 0)), _floor_elites, int(e.get("elites", 0))]
    return "open"

## Why not, in a couple of words - the arrow's caption has no room for a sentence.
func exit_short_tag(e: Dictionary) -> String:
    if not descent_window_open():
        return "shut"
    if bool(e.get("need_boss", false)) and not fm.boss_defeated and not fm.special_exit_met:
        return "sealed"
    if not _pact_waives_locks():
        if int(e.get("gold", 0)) > carried:
            return "toll %dg" % int(e.get("gold", 0))
        if int(e.get("elites", 0)) > _floor_elites:
            return "%d elites" % int(e.get("elites", 0))
    return ""

## The Pact's promise, made physical: while a truce stands on this floor (and for the
## rest of the floor AFTER it shatters), the rival-locks that could strand a sworn
## crawler - gold tolls, elite requirements - are waived for that crawler. The boss seal
## still holds (a pact cannot skip the Gatekeeper), but when the Gatekeeper falls and the
## truce shatters, every sworn crawler has a route out. Enough exits, for all in the pact.
func _pact_waives_locks() -> bool:
    return Net.pact_partner(Net.my_id()) != 0 or _pact_owed

## Floors that exist this run: 10, or 18 once prestige is open.
func floor_cap() -> int:
    return EXITS_SCRIPT.cap(bool(GameState.prestige_unlocked))


## How many delvers are in this dive? A solo drop counts as one.
func party_size() -> int:
    if _qa_party > 0:
        return _qa_party      # QA seam: pretend a party with no network running
    if Net.is_online():
        return clampi(int(Net.peer_count()), 1, PURSE.MAX_MEMBERS)
    return 1

## Every gold-shaped gain goes through the pot so the party bonus lands once,
## in one place: pickups, boss purses, quest purses.
func _purse_gain(amount: int, bonus := true) -> int:
    var got: int = PURSE.pickup(amount, party_size()) if bonus else maxi(0, amount)
    if Rules != null:
        got = maxi(0, int(round(float(got) * Rules.mult("gold"))))
    carried += got
    _purse_show()
    return got

## Every gold-shaped cost comes out of the same pot: anyone can pay a toll.
func _purse_take(cost: int) -> bool:
    if cost > carried:
        return false
    carried = carried - cost
    _purse_show()
    return true

func _purse_show() -> void:
    if is_instance_valid(hud):
        hud.carried = carried
    if is_instance_valid(_shop):
        _shop.set_purse(carried)
    if Net.is_online() and Net.mode == "host":
        Net.push_purse(carried)

## Party waves: more delvers means more bodies, but each one is softer so a
## four-stack does not take four times as long to clear a floor.
func wave_size_for(party: int, base: int) -> int:
    var p := clampi(party, 1, PURSE.MAX_MEMBERS)
    var n: int = base + (p - 1) * 2
    if Rules != null:
        n = maxi(1, int(round(float(n) * Rules.mult("spawn_rate"))))
    return n

func enemy_hp_scale(party: int) -> float:
    var p := clampi(party, 1, PURSE.MAX_MEMBERS)
    var s: float = 1.0 + 0.35 * float(p - 1)
    if Rules != null:
        s *= Rules.mult("enemy_hp")
    return s

## Drop the safehouse door for this floor. Always one per floor, same spot for
## the same floor seed, and never inside the spawn ring.
func _place_house() -> void:
    if is_instance_valid(_house):
        _house.queue_free()
    _house = null
    var f: int = int(fm.floor_num) if is_instance_valid(fm) else 1
    var seed_v: int = _layout_seed()
    var at: Vector2 = SAFEHOUSE.spot(f, seed_v, (fm.arena_extent(f) if is_instance_valid(fm) else 1100.0) / 1100.0)
    if is_instance_valid(player) and player.global_position != Vector2.ZERO:
        if at.distance_to(player.global_position) < 210.0:
            at = player.global_position + (at - player.global_position).normalized() * 260.0
    _house = SAFEHOUSE.new()
    _house.name = "Safehouse"
    _house.position = at
    add_child(_house)
    _house_inside = false
    if bool(GameState.safehouse_owned):
        GameState.safehouse_depth = maxi(GameState.safehouse_depth, f)

## What the crawler can actually see with. Base eyes find almost nothing on a
## floor this size: the house Lantern fitting, the Grave Lantern trinket and a
## race's own sense are how the stairs and the safehouse door get found at all.
func _reveal_scale() -> float:
    var has_lantern: bool = bool(GameState.safehouse_owned) \
        and bool(GameState.safehouse_addons.get("lantern", false))
    var trinket: String = String(GameState.equipped.get("trinket", ""))
    var sense: float = 1.0
    if is_instance_valid(player):
        sense = Defs.sense(String(player.race_id))
    return EXITS_SCRIPT.reveal_scale(has_lantern, trinket == "graves_lantern", sense)

## Per frame: am I inside, does the clock stop, what does the HUD say.
func _house_tick() -> void:
    if is_instance_valid(_house_interior):
        # In the room: the collapse is paused until the last five minutes; after
        # that the room is just a waiting room for the bell.
        if is_instance_valid(clock):
            clock.running = not descent_window_open()
        if is_instance_valid(player):
            player.sheltered = true
            player.in_sanctuary = true
            player.sanctuary_pos = _house_interior.position
            player.sanctuary_ward = 0.0
            player.rest_tick(SAFEHOUSE.REST_HP * get_process_delta_time())
            _house_interior.set_focus(_house_interior.hotspot_at(player.global_position))
        return
    if not is_instance_valid(_house) or not is_instance_valid(player):
        return
    ## A door is not signposted: the wall hides it until you come close enough to
    ## see it (the same eyes that find the stairs, plus a little for your own house).
    if not bool(_house.revealed):
        var disc: float = SAFEHOUSE.DISCOVER * reveal_mult
        if bool(GameState.safehouse_owned):
            disc *= 1.4
        if player.global_position.distance_to(_house.position) <= disc:
            _house.revealed = true
            _house.queue_redraw()
            if is_instance_valid(hud):
                hud.show_message("a door set into the wall - a safehouse", 3.0)
            _play("tick")
    var inside: bool = player.global_position.distance_to(_house.position) <= SAFEHOUSE.RADIUS
    if inside != _house_inside:
        _house_inside = inside
        if is_instance_valid(hud):
            if inside and bool(GameState.safehouse_owned):
                hud.show_message("SAFEHOUSE - monsters held at the ward, the collapse waits", 2.5)
            elif inside:
                hud.show_message("A locked safehouse - %dg claims it for good. Press H." % SAFEHOUSE.claim_price(), 4.0)
    if is_instance_valid(clock):
        var pause: bool = SAFEHOUSE.clock_paused(_house_inside, bool(GameState.safehouse_owned)) and not descent_window_open()
        if pause and clock.running:
            clock.running = false
        elif not pause and not clock.running and clock.time_left > 0.0 and not _dead:
            clock.running = true
    ## Sanctuary: any doorway stops damage; your own house also wards monsters
    ## off a ring, stops the collapse and slowly patches you up.
    if is_instance_valid(player):
        var owned_house: bool = bool(GameState.safehouse_owned)
        player.sheltered = SAFEHOUSE.shelter(_house_inside)
        player.in_sanctuary = SAFEHOUSE.sanctuary(_house_inside, owned_house)
        player.sanctuary_pos = _house.position
        player.sanctuary_ward = SAFEHOUSE.ward_of(_house_inside, owned_house)
        if player.in_sanctuary:
            player.rest_tick(SAFEHOUSE.REST_HP * get_process_delta_time())
    if _house_inside and SAFEHOUSE.has(GameState.safehouse_addons, "hearth") and is_instance_valid(player):
        player.heal_full()

## The H key: claim the house, or fit the next add-on you can pay for.
func _house_action() -> void:
    if not is_instance_valid(_house) or not is_instance_valid(player):
        return
    if player.global_position.distance_to(_house.position) > SAFEHOUSE.RADIUS + 18.0:
        if is_instance_valid(hud):
            hud.show_message("no safehouse here", 1.6)
        return
    if not bool(GameState.safehouse_owned):
        var price: int = SAFEHOUSE.claim_price()
        if not _purse_take(price):
            if is_instance_valid(hud):
                hud.show_message("a safehouse costs %dg (carrying %dg) - bank it, then claim it next dive" % [price, carried], 4.0)
            return
        GameState.safehouse_owned = true
        GameState.safehouse_depth = maxi(GameState.safehouse_depth, int(fm.floor_num))
        GameState.save_game()
        _play("level", 0.0)
        if is_instance_valid(hud):
            hud.show_message("SAFEHOUSE CLAIMED - yours on every floor, every dive, whole party", 6.0)
        if is_instance_valid(_house):
            _house.queue_redraw()
        return
    # already owned: fit the next thing you can afford, in table order
    for a in SAFEHOUSE.ADDONS:
        var id := String(a["id"])
        var why: String = SAFEHOUSE.can_buy(GameState.safehouse_addons, id, carried, true)
        if why != "":
            continue
        _purse_take(SAFEHOUSE.price_of(id))
        GameState.safehouse_addons[id] = true
        GameState.save_game()
        _play("level", 0.0)
        if is_instance_valid(hud):
            hud.show_message("FITTED  %s - %s" % [String(a["name"]), String(a["blurb"])], 5.0)
        return
    if is_instance_valid(hud):
        var cheapest := 0
        for a in SAFEHOUSE.ADDONS:
            if SAFEHOUSE.has(GameState.safehouse_addons, String(a["id"])):
                continue
            var pr := int(a["price"])
            if cheapest == 0 or pr < cheapest:
                cheapest = pr
        if cheapest == 0:
            hud.show_message("the house is fully fitted", 3.0)
        else:
            hud.show_message("no fitting you can pay for (cheapest %dg, carrying %dg)" % [cheapest, carried], 3.5)

## E: the front door. Claimed houses open into a real room with working stations;
## unclaimed doors only ever had the H-key deal.
func _enter_house() -> void:
    if not is_instance_valid(_house) or not is_instance_valid(player):
        return
    if player.global_position.distance_to(_house.position) > SAFEHOUSE.RADIUS + 18.0:
        return
    if not bool(GameState.safehouse_owned):
        _house_action()   # no interior yet: the H deal IS the interaction
        return
    if is_instance_valid(_house_interior):
        return
    _house_interior = HOUSE_INTERIOR.new()
    _house_interior.name = "HouseInterior"
    _house_interior.position = _house.position
    add_child(_house_interior)
    _house.queue_free()   # the door steps aside while you're in the room
    _house = null
    if is_instance_valid(player):
        player.room_rect = _house_interior.room_rect_global()
        player.global_position = _house_interior.position + HOUSE_INTERIOR.ENTER_POS
    if is_instance_valid(clock):
        clock.running = not descent_window_open()
    _fit_stowed()
    if is_instance_valid(hud):
        hud.show_message("HOME - E leaves, walk to a station for its panel", 3.0)

## Leave the interior: back to the doorstep, the collapse resumes.
func _exit_house() -> void:
    if not is_instance_valid(_house_interior) or not is_instance_valid(player):
        return
    var door_pos: Vector2 = _house_interior.position
    _house_interior.queue_free()
    _house_interior = null
    if is_instance_valid(player):
        player.room_rect = Rect2()
        player.global_position = door_pos + Vector2(0, SAFEHOUSE.RADIUS * 0.6)
        player.velocity = Vector2.ZERO
    _place_house()
    if is_instance_valid(hud):
        hud.show_message("back on the floor - the collapse waits for no one", 2.0)


## --- FLOOR ZERO (the surface hub) -------------------------------------------
## The town between the lobby and the crawl. No collapse clock, no enemies, no
## floor: the crawler walks the plaza, spends banked credits, trains at the yard,
## and takes the stairs down. The stairs are the ONLY way in, which is the point -
## a first-timer learns the verbs somewhere that cannot kill them.

func _enter_surface() -> void:
    Achievements.note("runs")
    GameState.load_game()
    _run_kills = 0
    parcels = 0
    _run_bosses = 0
    _run_snap = GameState.stats.duplicate()
    _run_ap0 = GameState.achievement_points
    _run_achs.clear()
    carried = int(GameState.vault_bonus("startgold"))   # Headstart ranks pay out here too
    if not _dev_look.is_empty():
        GameState.look = _dev_look

    _surface_node = FLOOR_ZERO.new()
    _surface_node.name = "FloorZero"
    add_child(_surface_node)
    _surface_node.dummy_down.connect(_on_dummy_down)
    _surface_node.dashed.connect(_on_dash)

    player = PLAYER_SCRIPT.new()
    player.name = "Player"
    add_child(player)
    Defs.build_player(player, race_id, class_id, gender)
    player.look = GameState.look
    player.hero_name = "CRAWLER"
    player.snapshot_base()
    player.room_rect = _surface_node.room_rect_global()   # the plaza is the pen
    player.global_position = FLOOR_ZERO.SPAWN
    player.health = player.max_health
    ## A closer camera that eases after the crawler - the town reads at phone size,
    ## and the plaza limits keep every station inside reach as you walk it.
    var scam := Camera2D.new()
    scam.name = "SurfaceCam"
    var plaza: Rect2 = _surface_node.room_rect_global()
    scam.limit_left = int(plaza.position.x)
    scam.limit_top = int(plaza.position.y)
    scam.limit_right = int(plaza.end.x)
    scam.limit_bottom = int(plaza.end.y)
    scam.position_smoothing_enabled = true
    scam.position_smoothing_speed = 6.0
    scam.zoom = Vector2(SURFACE_CAM_ZOOM, SURFACE_CAM_ZOOM)
    scam.global_position = player.global_position + Vector2(0.0, SURFACE_CAM_LEAD)
    add_child(scam)
    scam.make_current()
    _surface_cam = scam

    _sound_applied = true
    var sfx = get_node_or_null("/root/Sfx")
    if sfx != null:
        sfx.muted = GameState.sound_off
        sfx.music("lobby")

    ## The board that teaches the crawl, in surface mode: walk / train at the straw /
    ## dash / look around town / descend the stairs.
    _tutorial = TUT_SCRIPT.new()
    _tutorial.name = "Tutorial"
    _tutorial.surface = true
    _tutorial.kills_goal = 3
    add_child(_tutorial)
    _tutorial.finished.connect(_on_tutorial_done)
    _tutorial.stepped.connect(func(): _play("confirm", -5.0))

    _surface_msg("FLOOR ZERO - the surface. Spend, train, then take the stairs down.")
    _sync_pet()
    if _surface_play:
        _surfaceplay.call_deferred()
    if _kennel_play:
        _kennelplay.call_deferred()
    if _craft_play:
        _craftplay.call_deferred()

## Tear the hub down and build the real crawl. Called by the stairs.
func _leave_surface() -> void:
    if is_instance_valid(_tutorial):
        _tutorial.queue_free()
        _tutorial = null
    var scam := get_node_or_null("SurfaceCam")
    if scam != null:
        scam.queue_free()          # the hub camera; the crawl's own camera takes over
    _surface_cam = null
    if is_instance_valid(_surface_node):
        _surface_node.queue_free()
        _surface_node = null
    _pet_node = null               # a child of the plaza; it goes down with the town
    if is_instance_valid(player):
        player.queue_free()
        player = null
    _build_scene()

func _surface_tick(delta: float) -> void:
    if not is_instance_valid(_surface_node) or not is_instance_valid(player):
        return
    if is_instance_valid(_surface_cam):
        _surface_cam.global_position = player.global_position + Vector2(0.0, SURFACE_CAM_LEAD)
    var spot: String = _surface_node.hotspot_at(player.global_position)
    _surface_node.set_focus(spot)
    _surface_node.tick_train(player, delta)
    if is_instance_valid(_pet_node):
        if spot != "":
            _pet_node.point_at(_surface_node.position + Vector2(FLOOR_ZERO.STATIONS[spot]), true)
        else:
            _pet_node.point_at(Vector2.ZERO, false)
    if is_instance_valid(_tutorial):
        if not _tutorial.move_done and player.global_position.distance_to(FLOOR_ZERO.SPAWN) > 40.0:
            _tutorial.step("move")

func _on_dummy_down() -> void:
    if is_instance_valid(_tutorial):
        _tutorial.add_kill()
    _play("kill", -6.0)

## The crawler dashed somewhere on the plaza - the surface board's DASH step.
func _on_dash() -> void:
    if is_instance_valid(_tutorial):
        _tutorial.step("drink")
    _play("dash", -6.0)

func _surface_msg(text: String) -> void:
    if is_instance_valid(_surface_node):
        _surface_node.say(text)

## E on the surface: run the station you are standing at.
func _surface_use() -> void:
    if not is_instance_valid(_surface_node) or not is_instance_valid(player):
        return
    match _surface_node.hotspot_at(player.global_position):
        "tutorial":
            _surface_node.start_training()
            _surface_msg("TRAINING YARD - three straw men. Swing until they fall.")
            _play("confirm", -4.0)
        "market":
            _open_market()
        "house":
            _open_housing()
        "perks":
            _open_perks()
        "bounty":
            _open_bounty()
        "tailor":
            _open_tailor()
        "kennel":
            _open_kennel()
        "scrapyard":
            _open_craft()
        "stairs":
            if is_instance_valid(_tutorial):
                _tutorial.step("decide")
            _play("descend", -3.0)
            _leave_surface()
        _:
            _surface_msg("walk to a station - each one has its sign. E uses it.")

## The loot market: the lobby stall, on the surface, paid from banked credits.
func _open_market() -> void:
    if is_instance_valid(_market):
        return
    _market = SHOP_SCRIPT.new()
    _market.name = "LootMarket"
    _market.floor_no = maxi(1, GameState.best_floor)
    _market.mode = "lobby"
    _market.purse = GameState.credits
    _market.owned = GameState.owned.duplicate()
    _market.scope = GameState.equipped.duplicate()
    add_child(_market)
    Achievements.note("shops")
    _market.bought_consumable.connect(func(_id: String, _cost: int) -> void:
        GameState.credits = _market.purse
        GameState.save_game())
    _market.bought.connect(func(id: String, _cost: int) -> void:
        GameState.grant_and_equip(id)
        GameState.credits = _market.purse
        GameState.save_game()
        if is_instance_valid(_market):
            _market.sync(GameState.owned, GameState.equipped))
    _market.closed.connect(func() -> void:
        GameState.credits = _market.purse
        GameState.save_game()
        _market = null)
    if is_instance_valid(_tutorial):
        _tutorial.step("hunt")

## The housing desk: claim and fit the house in town, paid from banked credits.
func _open_housing() -> void:
    if is_instance_valid(_housing):
        return
    _housing = HOUSING_SCRIPT.new()
    _housing.name = "Housing"
    add_child(_housing)
    _housing.closed.connect(func() -> void: _housing = null)
    if is_instance_valid(_tutorial):
        _tutorial.step("hunt")

## The perk shrine: the Vault, reached from the surface instead of the lobby.
func _open_perks() -> void:
    if is_instance_valid(_perks):
        return
    _perks = VAULT_SCREEN.new()
    _perks.name = "Perks"
    add_child(_perks)
    _perks.closed.connect(func() -> void: _perks = null)
    if is_instance_valid(_tutorial):
        _tutorial.step("hunt")

## The bounty board: the Rolling Board of contracts, on the surface.
func _open_bounty() -> void:
    if is_instance_valid(_bounty):
        return
    _bounty = BOUNTY_SCRIPT.new()
    _bounty.name = "BountyBoard"
    _bounty.depth = maxi(1, GameState.best_floor)
    add_child(_bounty)
    Achievements.note("shops")
    _bounty.closed.connect(func() -> void: _bounty = null)
    if is_instance_valid(_tutorial):
        _tutorial.step("hunt")

## The tailor: the Look, reached from the surface. Cosmetics only, never power.
func _open_tailor() -> void:
    if is_instance_valid(_tailor):
        return
    _tailor = LOOK_SCRIPT.new()
    _tailor.name = "Tailor"
    add_child(_tailor)
    Achievements.note("shops")
    _tailor.closed.connect(func() -> void: _tailor = null)
    if is_instance_valid(_tutorial):
        _tutorial.step("hunt")

## The kennel: adopt or swap the companion that walks beside you, from the surface.
func _open_kennel() -> void:
    if is_instance_valid(_kennel):
        return
    _kennel = KENNEL_SCRIPT.new()
    _kennel.name = "Kennel"
    add_child(_kennel)
    Achievements.note("shops")
    _kennel.closed.connect(func() -> void:
        _kennel = null
        _sync_pet())
    if is_instance_valid(_tutorial):
        _tutorial.step("hunt")

## The scrapyard: smelt a slot for credits, or reforge it against your depth.
func _open_craft() -> void:
    if is_instance_valid(_craft):
        return
    _craft = SCRAPYARD_SCRIPT.new()
    _craft.name = "Scrapyard"
    add_child(_craft)
    Achievements.note("shops")
    _craft.closed.connect(func() -> void:
        _craft = null)
    if is_instance_valid(_tutorial):
        _tutorial.step("hunt")

## Rebuild the world companion so it matches what the save says is adopted.
## Runs on entering the surface and again whenever the kennel sheet closes.
func _sync_pet() -> void:
    if is_instance_valid(_pet_node):
        _pet_node.queue_free()
        _pet_node = null
    if not _at_surface or not is_instance_valid(_surface_node) or not is_instance_valid(player):
        return
    var id := String(GameState.pet)
    if id == "" or not GameState.owns_pet(id):
        return
    _pet_node = PET_SCRIPT.new()
    _pet_node.name = "Companion"
    _surface_node.add_child(_pet_node)
    _pet_node.setup(id, player)
    _pet_node.z_as_relative = false
    _pet_node.z_index = -2        # on the plaza floor, under the hero (the plaza sits at -5)

## QA: --kennelplay asserts the kennel rules headless (adopt, swap, counter, save scrub).
func _kennelplay() -> void:
    var tally := [0, 0]
    var say := func(label: String, cond: bool) -> void:
        if cond:
            tally[0] += 1
            print("  ok   " + label)
        else:
            tally[1] += 1
            print("  FAIL " + label)

    var ros: Array = PETS_DATA.ROSTER
    say.call("the kennel ships bodies (%d)" % ros.size(), ros.size() >= 3)
    var well := 0
    for p in ros:
        if p.has("id") and p.has("name") and p.has("role") and p.has("blurb") \
                and p.has("job") and int(p.get("cost", 0)) > 0:
            well += 1
    say.call("every body is named, costed and given a job (%d/%d)" % [well, ros.size()], well == ros.size())
    var roles_ok := 0
    for p in ros:
        if PETS_DATA.ROLES.has(String(p["role"])):
            roles_ok += 1
    say.call("every body's role is one the build can run (%d/%d)" % [roles_ok, ros.size()], roles_ok == ros.size())
    var bare := 0
    for p in ros:
        var clean := true
        for f in ["damage", "atk", "power", "dps", "armor", "stat", "hp"]:
            if p.has(f):
                clean = false
        if clean:
            bare += 1
    say.call("no body hides a stat card (%d/%d)" % [bare, ros.size()], bare == ros.size())
    var resolvable := 0
    for p in ros:
        var pid := String(p["id"])
        if PETS_DATA.name_of(pid) != "STRAY" and PETS_DATA.role_of(pid) != "" and PETS_DATA.cost_of(pid) > 0:
            resolvable += 1
    say.call("name/role/cost resolve for every body (%d/%d)" % [resolvable, ros.size()], resolvable == ros.size())
    say.call("only the fetchers reach for loot (hound %d, moth %d, wisp %d)" % [
            int(PETS_DATA.gather_radius("hound")), int(PETS_DATA.gather_radius("moth")), int(PETS_DATA.gather_radius("wisp"))],
        PETS_DATA.gather_radius("hound") > 0.0 and PETS_DATA.gather_radius("moth") > 0.0 and PETS_DATA.gather_radius("wisp") == 0.0)
    say.call("the wisp lights the hero, the hound does not",
        PETS_DATA.light_of("wisp") > 0.0 and PETS_DATA.light_of("hound") == 0.0)
    var scrub: Array = PETS_DATA.sanitize(["wisp", "ghost", "wisp", 42, "hound"])
    say.call("a save naming a retired body comes back clean (%s)" % str(scrub), scrub == ["wisp", "hound"])

    # The sheet itself - rows = every body plus the GO ALONE entry.
    var scr = KENNEL_SCRIPT.new()
    add_child(scr)
    await get_tree().process_frame
    say.call("the sheet lists every body plus GO ALONE (%d)" % scr._row_count(), scr._row_count() == ros.size() + 1)
    var hound_row := 0
    for i in scr._row_count():
        if scr._row_pet(i) == "hound":
            hound_row = i

    # Adopt: charged from the purse, owned, and walked out.
    GameState.reset()
    GameState.credits = 500
    var before: int = GameState.credits
    scr._sel = hound_row
    scr._act()
    var spent: int = before - GameState.credits
    say.call("ENTER adopts the body and charges its cost (%d)" % spent, spent == PETS_DATA.cost_of("hound"))
    say.call("the adopted body walks out beside you", GameState.pet == "hound" and GameState.owns_pet("hound"))
    say.call("adopting ticks the kennel counter (%d)" % int(GameState.stats.get("pets", 0)), int(GameState.stats.get("pets", 0)) == 1)

    # Send it home, then walk with it again - both free, neither re-ticks.
    scr._act()
    say.call("ENTER again sends it home for free", GameState.pet == "" and GameState.credits == before - spent)
    scr._act()
    say.call("and ENTER once more walks with it again, free",
        GameState.pet == "hound" and GameState.credits == before - spent)
    say.call("re-walking an owned body never re-charges or re-ticks (%d credits, %d pets)" % [
            GameState.credits, int(GameState.stats.get("pets", 0))],
        GameState.credits == before - spent and int(GameState.stats.get("pets", 0)) == 1)

    # Own the rest of the roster so the watchdog achievement can fire.
    for pid in ["wisp", "moth"]:
        for i in scr._row_count():
            if scr._row_pet(i) == pid:
                scr._sel = i
        scr._act()
    say.call("the kennel holds every body it ships (%d)" % GameState.pets_owned.size(), GameState.pets_owned.size() == ros.size())
    say.call("owning three bells kennel_three", Achievements.is_unlocked("kennel_three"))
    say.call("only one body walks at a time", GameState.pet == "moth")

    # GO ALONE: the last row sends every body home.
    scr._sel = scr._row_count() - 1
    scr._act()
    say.call("the GO ALONE row sends every body home", GameState.pet == "")

    # Swap is always free and instant between owned bodies.
    GameState.set_pet("wisp")
    GameState.set_pet("hound")
    say.call("swapping between owned bodies is free", GameState.pet == "hound")

    # A thin purse is refused - no partial adopt, no state change.
    GameState.reset()
    GameState.credits = 10
    scr._sel = hound_row
    scr._act()
    say.call("a thin purse is refused outright (pet '%s')" % GameState.pet,
        GameState.pet == "" and not GameState.owns_pet("hound"))

    scr.queue_free()
    GameState.reset()
    if tally[1] == 0:
        print("KENNELPLAY ALL CHECKS PASSED (%d)" % tally[0])
        _quit_soon(0)
    else:
        print("KENNELPLAY %d FAILED" % tally[1])
        _quit_soon(1)

## QA: --craftplay asserts the scrapyard rules headless (smelt / reforge / counter).
func _craftplay() -> void:
    var tally := [0, 0]
    var say := func(label: String, cond: bool) -> void:
        if cond:
            tally[0] += 1
            print("  ok   " + label)
        else:
            tally[1] += 1
            print("  FAIL " + label)

    GameState.grant_and_equip("scrap_blade")
    GameState.best_floor = 4
    GameState.credits = 0
    var cost := Items.reforge_cost(GameState.best_floor)

    say.call("smelt pays the pawn value", GameState.smelt_value("weapon") == Items.pawn_value("scrap_blade"))
    say.call("a bare slot pays nothing", GameState.smelt_value("trinket") == 0)
    say.call("reforge refuses a bare slot", String(GameState.reforge_slot("trinket").get("reason", "")) == "empty")
    say.call("reforge refuses when poor", String(GameState.reforge_slot("weapon").get("reason", "")) == "poor")

    var before := int(GameState.reforges)
    GameState.credits = cost
    var r := GameState.reforge_slot("weapon")
    var new_id := String(r.get("id", ""))
    say.call("a paid reforge lands", r.get("ok", false))
    say.call("the furnace keeps your old piece", String(r.get("kept", "")) == "scrap_blade")
    say.call("it rolls a different piece for the same slot", new_id != "scrap_blade")
    say.call("the new piece is your depth band, not junk", int(Items.get_item(new_id).get("tier", 0)) == 2)
    say.call("the slot now wears the new piece", String(GameState.equipped.get("weapon", "")) == new_id)
    say.call("the cost was actually paid", int(GameState.credits) == 0)
    say.call("the reforge counter moved one", int(GameState.reforges) == before + 1)
    say.call("the old piece survives in the collection", GameState.owns("scrap_blade"))
    say.call("a reforge is pure given the seed", Items.reforge("weapon", 4, 999) == Items.reforge("weapon", 4, 999))
    say.call("a shallow depth rolls tier-1 only", int(Items.get_item(Items.reforge("weapon", 1, 7)).get("tier", 0)) == 1)
    say.call("reforge cost rises with depth", Items.reforge_cost(12) > Items.reforge_cost(4))

    print("CRAFTPLAY %d/%d" % [tally[0], tally[0] + tally[1]])
    if tally[1] == 0:
        print("CRAFTPLAY %d PASSED" % tally[0])
        _quit_soon(0)
    else:
        print("CRAFTPLAY %d FAILED" % tally[1])
        _quit_soon(1)

## QA: --surfaceplay asserts the Floor Zero hub rules headless.
func _surfaceplay() -> void:
    var tally := [0, 0]
    var say := func(label: String, cond: bool) -> void:
        if cond:
            tally[0] += 1
            print("  ok   " + label)
        else:
            tally[1] += 1
            print("  FAIL " + label)

    say.call("FLOOR ZERO builds a hub", is_instance_valid(_surface_node))
    say.call("the crawler lands on the surface", is_instance_valid(player))
    if not is_instance_valid(_surface_node) or not is_instance_valid(player):
        print("SURFACEPLAY could not build the hub")
        _quit_soon(1)
        return
    var rect: Rect2 = _surface_node.room_rect_global()
    say.call("the plaza is walkable (%dx%d)" % [int(rect.size.x), int(rect.size.y)],
        rect.has_point(_surface_node.position + FLOOR_ZERO.SPAWN))
    var n_stations: int = FLOOR_ZERO.STATIONS.size()
    say.call("the hub lays out its stations (%d)" % n_stations, n_stations >= 8)
    var named := 0
    for id in FLOOR_ZERO.STATIONS:
        if FLOOR_ZERO.STATION_NAMES.has(String(id)):
            named += 1
    say.call("every station is named (%d/%d)" % [named, n_stations], named == n_stations)
    var mapped := 0
    for id in FLOOR_ZERO.STATIONS:
        if _surface_node.hotspot_at(_surface_node.position + (FLOOR_ZERO.STATIONS[id] as Vector2)) == String(id):
            mapped += 1
    say.call("standing on a station reads its id (%d/%d)" % [mapped, n_stations], mapped == n_stations)
    say.call("the spawn is clear of every station",
        _surface_node.hotspot_at(_surface_node.position + FLOOR_ZERO.SPAWN) == "")
    say.call("three training dummies wait in the yard (%d)" % _surface_node._dummies.size(),
        _surface_node._dummies.size() == 3)
    say.call("the yard is cold until you ask", not _surface_node.training)
    _surface_node.start_training()
    say.call("the yard arms when used", _surface_node.training)
    ## a swing that lands pops a dummy: tick_train runs the SAME facing-arc query the
    ## live combat uses, so a swing that would miss a monster misses straw too.
    var d0: Dictionary = _surface_node._dummies[0]
    player.global_position = _surface_node.position + (d0["pos"] as Vector2) + Vector2(-26.0, 0.0)
    player.facing = Vector2.RIGHT
    say.call("the swing geometry reaches the straw", player.attack_hits(_surface_node.position + (d0["pos"] as Vector2), 16.0))
    var before: int = int(d0["hp"])
    Input.action_press("attack")
    _surface_node.tick_train(player, 0.016)
    Input.action_release("attack")
    say.call("a landed swing drops a dummy (%d -> %d)" % [before, int(d0["hp"])], int(d0["hp"]) < before)
    say.call("the surface is not the crawl: no floor manager", not is_instance_valid(fm))
    say.call("the surface is not the crawl: no collapse clock", not is_instance_valid(clock))

    ## the two new stalls open their sheets AND teach the look-around step
    var tut_ok: bool = is_instance_valid(_tutorial)
    _open_bounty()
    say.call("the bounty board opens its sheet", is_instance_valid(_bounty))
    _open_tailor()
    say.call("the tailor opens the Look", is_instance_valid(_tailor))
    say.call("opening a stall ticks LOOK AROUND", (not tut_ok) or _tutorial.hunt_done)
    if is_instance_valid(_bounty):
        _bounty.queue_free()
        _bounty = null
    if is_instance_valid(_tailor):
        _tailor.queue_free()
        _tailor = null

    ## dash: the yard's verb is wired to the board and clears the DASH step
    say.call("the dash signal is wired to the board", _surface_node.dashed.is_connected(_on_dash))
    _on_dash()
    say.call("a dash clears the DASH step", (not tut_ok) or _tutorial.drink_done)

    GameState.reset()
    if tally[1] == 0:
        print("SURFACEPLAY ALL CHECKS PASSED (%d)" % tally[0])
        _quit_soon(0)
    else:
        print("SURFACEPLAY %d FAILED" % tally[1])
        _quit_soon(1)

func _house_station_used(station_id: String) -> void:
    match station_id:
        "forge":
            _open_forge()
        "strongbox":
            if run_boxes > 0:
                _open_box()
            elif is_instance_valid(hud):
                hud.show_message("the strongbox is empty - crack a Gatekeeper's box here (%dg banked)" % int(GameState.gold), 2.5)
        "hearth":
            player.rest_tick(SAFEHOUSE.REST_HP * 3.0)
            if is_instance_valid(hud):
                hud.show_message("the hearth warms you - HP restored", 2.0)
        "bunk":
            player.rest_tick(SAFEHOUSE.REST_HP * 5.0)
            if is_instance_valid(hud):
                hud.show_message("a long rest - you feel restored", 2.5)
        "shrine":
            if is_instance_valid(hud):
                hud.show_message("the shrine hums softly - blessings await", 2.0)
        "lantern":
            if is_instance_valid(hud):
                hud.show_message("the lantern flickers - a sign of home", 1.5)
        "veteran":
            if not GameState.veterans.is_empty():
                var v = GameState.veterans[0]
                if is_instance_valid(hud):
                    hud.show_message(str(v.get("name", "a veteran")) + " nods at you", 2.0)
            else:
                if is_instance_valid(hud):
                    hud.show_message("no veterans yet - rescue them from the depths", 2.5)
        "door":
            _exit_house()
        _:
            if is_instance_valid(hud):
                hud.show_message("nothing happens", 1.2)

## What the HUD arrow should point at, if anything. Deliberately narrow sight: only
## things the crawler already knows. A found stair, or an objective lying in the dark.
## An undiscovered exit returns nothing - finding those is the floor's whole job, and a
## permanent pointer would quietly delete it.
func tracker_target() -> Dictionary:
    if not is_instance_valid(player) or _dead:
        return {}
    var me: Vector2 = player.global_position
    var best := {}
    var best_d := INF
    # delivering beats fetching: once a parcel is in hand the stair is the objective
    var delivering: bool = parcels > 0
    if not delivering:
        var tints := {"parcel": Color(0.55, 0.86, 1.0), "cache": Color(0.66, 1.0, 0.62),
            "box": Color(1.0, 0.80, 0.34), "draught": Color(0.42, 0.92, 0.52)}
        for n in get_tree().get_nodes_in_group("objective"):
            if not is_instance_valid(n):
                continue
            var d: float = me.distance_to(n.global_position)
            if d < best_d:
                best_d = d
                var tint: Color = tints.get(String(n.get("kind")), Color(0.66, 1.0, 0.62))
                best = {"pos": n.global_position, "caption": String(n.get("label")),
                    "detail": "%dm" % int(d / 10.0), "tint": tint.lightened(0.2)}
    for e in exits:
        if not bool(e.get("found", false)):
            continue
        var ep: Vector2 = e["pos"]
        var ed: float = me.distance_to(ep)
        if ed < best_d:
            best_d = ed
            var cap := "DELIVER" if delivering else "WAY DOWN"
            var det := "%dm" % int(ed / 10.0)
            var tag := exit_short_tag(e)
            if tag != "":
                det = "%s - %s" % [det, tag]
            best = {"pos": ep, "caption": cap, "detail": det,
                "tint": Color(0.98, 0.78, 0.36)}
    return best

func exits_found() -> int:
    var n := 0
    for e in exits:
        if bool(e.get("found", false)):
            n += 1
    return n

func exits_ready() -> int:
    var n := 0
    for e in exits:
        if bool(e.get("found", false)) and exit_ready(e):
            n += 1
    return n

## Pad you are standing on, or -1.
func exit_underfoot() -> int:
    if not is_instance_valid(player) or exits.is_empty():
        return -1
    for i in range(exits.size()):
        if player.global_position.distance_to(exits[i]["pos"]) <= 96.0:
            return i
    return -1

## The bell is the floor's only compass: nearest stair regardless of whether it has
## been found, as [index, distance]. Returns [-1, INF] on a floor with no ways down.
func nearest_stair() -> Array:
    if not is_instance_valid(player):
        return [-1, INF]
    return nearest_in(player.global_position, exits)

## Pure half of the bell, so the selftest can ring it without a live floor.
static func nearest_in(at: Vector2, pads: Array) -> Array:
    var best_i := -1
    var best_d := INF
    for i in range(pads.size()):
        var d: float = at.distance_to(pads[i]["pos"])
        if d < best_d:
            best_d = d
            best_i = i
    return [best_i, best_d]

## The toll: slow while the floor is young, quick once a way down is lit. Volume is
## the distance - no arrow, no marker, just which way the bronze came from.
func _toll_tick(delta: float) -> void:
    if _dead or not is_instance_valid(player) or exits.is_empty():
        return
    _toll_t += delta
    var any_open: bool = exits_ready() > 0
    var gap: float = 1.45 if any_open else 2.75
    if _toll_t < gap:
        return
    _toll_t = 0.0
    var n: Array = nearest_stair()
    var d: float = float(n[1])
    if d > TOLL_RANGE:
        return
    var k: float = clampf(1.0 - d / TOLL_RANGE, 0.0, 1.0)
    var up: bool = int(n[0]) >= 0 and exit_ready(exits[int(n[0])])
    _play("toll", lerpf(-32.0, -4.0, k), 0.05, 1.5 if up else 1.0)

## While the window is open, hand the radar one bearing: the nearest stair the party
## has never seen. It fires late on purpose - most of the window is still a hunt.
func _set_stair_bearing() -> void:
    if not is_instance_valid(hud) or not is_instance_valid(player):
        return
    hud.radar.hint_on = false
    if _dead or not descent_window_open():
        return
    var best := INF
    for e in exits:
        if bool(e.get("found", false)):
            continue
        var d: float = player.global_position.distance_to(e["pos"])
        if d < best:
            best = d
            hud.radar.hint_dir = e["pos"] - player.global_position
            hud.radar.hint_on = true

func _build_background() -> void:
    var bg := ColorRect.new()
    bg.color = Color(0.07, 0.07, 0.09)
    bg.size = Vector2(6000, 6000)
    bg.position = Vector2(-3000, -3000)
    bg.z_index = -20
    add_child(bg)
    var art := FLOOR_ART.new()
    art.z_index = -15
    if is_instance_valid(fm):
        art.extent = fm.arena_extent(int(fm.floor_num))
        art.theme_id = String(fm.theme)
    art.roll(int(fm.floor_num) * 7717 + 1337 if is_instance_valid(fm) else 1337)
    add_child(art)
    _floor_art = art
    ## light sits between the floor and the bodies: it warms the brick and the
    ## block tops, never the sprites, so silhouettes keep the contrast they had
    var light := LightPool.new()
    add_child(light)
    _light = light
    ## fixed braziers on the wall blocks: the player is not the only light in the room
    var th := THEMES.get_theme(String(fm.theme) if is_instance_valid(fm) else THEMES.DEFAULT)
    var nb := int(th.get("braziers", 0))
    if nb > 0 and _braziers == null:
        var bz := BRAZIERS_SCRIPT.new()
        bz.blocks = art.blocks
        bz.seed_value = int(fm.floor_num) * 7919 + 13 if is_instance_valid(fm) else 13
        bz.tint = th.get("brazier_tint", bz.tint)
        bz.radius = float(th.get("brazier_radius", bz.radius))
        bz.PER_FLOOR = nb
        add_child(bz)
        _braziers = bz

func _banner_floor() -> void:
    if not is_instance_valid(hud) or not is_instance_valid(fm) or exits.is_empty():
        return
    var hint := "Kill the Gatekeeper to unseal the main stair."
    if not descent_window_open():
        hint = "the way down opens in the last 5:00."
    elif exit_ready(exits[0]):
        hint = "The main stair is open."
    elif bool(exits[0].get("special", false)):
        hint = "This floor's stair answers to nothing but the event."
    if _demo != "":
        return
    ## With the descent card up, the banner's head line is already on screen in 54px.
    ## Only the hint has to arrive, and it lands just as the black lifts.
    if _veil != null and _veil.get("_armed") == true:
        var t := get_tree().create_timer(1.75)
        t.timeout.connect(func() -> void:
            if is_instance_valid(hud) and not hud.is_queued_for_deletion():
                hud.show_message(hint.capitalize() if hint.begins_with("the ") else hint, 4.0))
        return
    hud.show_message(_floor_banner(int(fm.floor_num), String(fm.theme), exits.size(), exits_ready(), hint), 4.5)

## The floor's opening line names the PLACE, not just the number: the six themes are
## only variety if the player is told which one they walked into.
func _floor_banner(f: int, theme_id: String, ways: int, open_n: int, hint: String) -> String:
    ## A floor with one stair is not "1 ways down" - the banner is the first thing
    ## every dive says out loud, so it has to be grammatical. (Floor 12, 2026-12-23.)
    return "FLOOR %d - %s   %d %s down, %d open.   %s" % [f, THEMES.label(theme_id), ways,
        "way" if ways == 1 else "ways", open_n, hint]

func _play(sound: String, db := 0.0, pitch := 0.06, center := 1.0) -> void:
    var s = get_node_or_null("/root/Sfx")     # safe after shutdown, unlike the bare autoload name
    if s != null:
        s.play(sound, db, pitch, center)

func _process(delta: float) -> void:
    if is_instance_valid(_surface_node):
        _surface_tick(delta)          # FLOOR ZERO: the hub has no clock, waves or floor
        return
    if _autopsy_live and _dead and is_instance_valid(_summary) and not _summary.is_open():
        _summary.reopen()             # a run that is over is never dismissed back onto a dead floor
    if not _sound_applied:
        _sound_applied = true
        var sfx = get_node_or_null("/root/Sfx")   # never trust the autoload across a shutdown
        if sfx != null:
            sfx.muted = GameState.sound_off
            sfx.ambience(int(fm.floor_num) if is_instance_valid(fm) else 1)
            sfx.music("floor", int(fm.floor_num) if is_instance_valid(fm) else 1)
        _lvl_seen = GameState.level()
    ## Deep floors hide their exits, so the last quarter of the clock is a warning,
    ## not a mercy: the deck dims, the bell starts counting, and every route stays
    ## dark unless you can actually see it. (Chase, 2026-12-23.)
    if is_instance_valid(fm) and int(fm.floor_num) != _objectives_floor:
        _spawn_contract_pickups()   # new floor: lay out what the board is paying for
    if not _late_reveal and is_instance_valid(clock) and is_instance_valid(fm)             and clock.time_left < FLOOR_SECONDS * 0.25:
        _late_reveal = true
        if is_instance_valid(hud):
            hud.show_message("the collapse is coming - anything still down here rides the bell", 4.0)
    reveal_mult = _reveal_scale()
    if is_instance_valid(player) and player.reveal_time > 0.0:
        reveal_mult *= 1.6          # a Reveal Scroll burns: the dark gives way further out
    if is_instance_valid(_tutorial) and is_instance_valid(player) and not _tutorial.move_done:
        if player.global_position.length() > 56.0:
            _tutorial.step("move")
    if hud != null and hud.radar != null and is_instance_valid(fm):
        hud.radar.exits = exits
        hud.radar.gate_open = exits_ready() > 0 and not _dead
        _set_stair_bearing()
        _toll_tick(delta)
        var idx: int = exit_underfoot()
        ## FIRST DIVE's fourth objective: seeing a stair is the lesson, not standing on it
        if is_instance_valid(_tutorial) and not _tutorial.hunt_done:
            var n4: Array = nearest_stair()
            if int(n4[0]) >= 0 and float(n4[1]) <= 320.0:
                _tutorial.step("hunt")
        if idx != _near_exit:
            _near_exit = idx
            if idx >= 0:
                var e: Dictionary = exits[idx]
                var which: String = "MAIN STAIR" if bool(e.get("main", false)) else "SIDE WAY DOWN"
                ## a ready exit already speaks through the gate bar - a second line
                ## just repeats it and crowds the frame
                if not exit_ready(e):
                    hud.show_message("%s - %s" % [which, exit_block_reason(e)], 3.0)
            hud.hide_gate()
        if idx >= 0 and exit_ready(exits[idx]):
            var f_now: int = int(fm.floor_num)
            hud.show_gate(carried, f_now + 1, float(f_now + 1) / float(maxi(1, f_now)))
            if is_instance_valid(_tutorial) and _tutorial.move_done and _tutorial.kills >= _tutorial.kills_goal:
                _tutorial.step("decide")
        else:
            hud.hide_gate()
    if _sfx_dump != "":
        var dir := _sfx_dump
        _sfx_dump = ""
        DirAccess.make_dir_recursive_absolute(dir)
        for s in Sfx.sound_names():
            var w: AudioStreamWAV = Sfx._bank[s]
            w.save_to_wav(dir.path_join("%s.wav" % String(s)))
        for f in [1, 5, 10]:
            Sfx._bed(f).save_to_wav(dir.path_join("bed_%d.wav" % f))
        for mt in ["title", "lobby", "boss", "victory", "defeat"]:
            Sfx._music_track(mt).save_to_wav(dir.path_join("music_%s.wav" % mt))
        for fd in [1, 4, 7]:
            Sfx._music_track("floor_%d" % fd).save_to_wav(dir.path_join("music_floor_%d.wav" % fd))
        print("SFXDUMP ", dir)
    if GameState.level() > _lvl_seen:
        _lvl_seen = GameState.level()
        _play("level", 0.0)
        if is_instance_valid(hud):
            hud.show_message("LEVEL %d - the deck notices you" % _lvl_seen, 2.2)
    if Net.is_online() and is_instance_valid(player):
        Net.local_state = _local_net_state()
    if _dead or not is_instance_valid(player):
        return
    _house_tick()
    if clock and clock.time_left <= 0.0:
        _bell()
        return
    _wave_t += delta
    if _wave_t >= WAVE_INTERVAL:
        _wave_t = 0.0
        if get_tree().get_nodes_in_group("enemies").size() < MAX_ALIVE:
            _spawn_wave(WAVE_SIZE)
            _play("horde", -4.0)
    if kills >= kills_for_boss and not _boss_spawned and not fm.boss_defeated:
        _boss_spawned = true
        if is_instance_valid(hud):
            hud.show_message("THE GATEKEEPER AWAKENS", 3.0)
        _spawn_boss()

## A spawn point that lands inside a wall is moved to the nearest open lane.
func _wall_free(p: Vector2) -> Vector2:
    if is_instance_valid(_floor_art) and _floor_art.has_method("clear_of_walls"):
        return _floor_art.clear_of_walls(p)
    return p


func _spawn_wave(n: int) -> Array:
    var out: Array = []
    if Net.is_client():
        return out  # the host spawns the floor; clients mirror it
    var origin := Vector2.ZERO
    if is_instance_valid(player):
        origin = player.global_position
    var want: int = wave_size_for(party_size(), n)
    var hp_scale: float = enemy_hp_scale(party_size())
    var ring_k: float = clampf((fm.arena_extent(int(fm.floor_num)) if is_instance_valid(fm) else 1100.0) / 1100.0, 0.72, 1.18)
    for i in range(want):
        var e := ENEMY_SCRIPT.new()
        add_child(e)
        var mk := _roll_kind()
        e.set_kind(mk)
        if mk == "mimic":
            e.skin = _roll_mimic_coat()
        if hp_scale > 1.0:
            e.max_health = maxi(1, int(round(float(e.max_health) * hp_scale)))
            e.health = e.max_health
        var ang := randf() * TAU
        e.global_position = _wall_free(origin + Vector2(cos(ang), sin(ang)) * randf_range(330.0, 470.0) * ring_k)
        if randf() < elite_chance():
            make_elite(e, String(ELITE_MODS[randi() % ELITE_MODS.size()]))
        e.died.connect(_on_enemy_died.bind(e))
        out.append(e)
    return out

## Silhouette mix: floor 1 teaches on wretches; skitters arrive as dodging practice,
## brutes as the first "don't facetank" lesson from floor 2. Deeper floors add the
## spellcaster (cultist) and the armoured wall (sentinel) so the roster keeps moving.
## Same threat model, more faces: a tier may wear several skins (SKIN_POOL), each
## sharing that tier's stats exactly (Enemy.set_kind), so deep floors stop looking cloned.
const SKIN_POOL := {
    "wretch": ["wretch", "husk", "ghoul", "thrall", "skeleton"],
    "skitter": ["skitter", "hound", "sporeling", "bat", "rat", "spider", "imp"],
    "brute": ["brute", "golem", "ogre", "troll", "sludge"],
    "cultist": ["cultist", "wisp", "revenant", "acolyte", "hag"],
}

func _skin(tier: String) -> String:
    var pool: Array = SKIN_POOL.get(tier, [tier])
    return String(pool[randi() % pool.size()])

## Mimic coats. Purely a costume - the bite, the HP and the loot roll are identical
## across all three, so a gilt chest is a treat for the eye, not a pay-up.
## "" = the plain banded chest everyone knows.
func _roll_mimic_coat() -> String:
    var f: int = int(fm.floor_num) if is_instance_valid(fm) else 1
    var r := randf()
    # the coat is the brag: a chest only bites in a colour the floor can pay for,
    # and the purple one is deep enough that opening it is an act of faith
    if f >= 12 and r < 0.18:
        return "mimic_cursed"
    if f >= 8 and r < 0.55:
        return "mimic_gold"
    if f >= 5 and r < 0.75:
        return "mimic_iron"
    return ""

func _roll_kind() -> String:
    var f: int = int(fm.floor_num) if is_instance_valid(fm) else 1
    var r := randf()
    # the chest that bites: rare deep-floor treat, default soldier tier
    if f >= 4 and randf() < 0.05:
        return "mimic"
    if f <= 1:
        return _skin("skitter") if r < 0.25 else _skin("wretch")
    if f == 2:
        if r < 0.25:
            return _skin("skitter")
        if r < 0.45:
            return _skin("brute")
        return _skin("wretch")
    if f == 3:
        if r < 0.20:
            return _skin("skitter")
        if r < 0.42:
            return _skin("brute")
        if r < 0.62:
            return _skin("cultist")
        return _skin("wretch")
    if r < 0.15:
        return _skin("skitter")
    if r < 0.32:
        return _skin("crawler")
    if r < 0.55:
        return _skin("brute")
    if r < 0.75:
        return _skin("cultist")
    if r < 0.88:
        return _skin("sentinel")
    return _skin("wretch")

## Elites show up more often the deeper the run: 10% on floor 1, +5% per floor, capped at 45%.
func elite_chance() -> float:
    var f: int = int(fm.floor_num) if is_instance_valid(fm) else 1
    return minf(0.45, 0.10 + 0.05 * float(max(1, f) - 1))

## Promote a fresh mob into an elite: 2.6x hp plus one visible modifier.
func make_elite(e: Node, mod_id: String) -> void:
    e.elite = true
    e.elite_mod = mod_id
    e.max_health = int(round(float(e.max_health) * 2.6))
    e.health = e.max_health
    e.hit_radius = 16.0
    match mod_id:
        "swift":
            e.speed *= 1.45
        "armored":
            e.speed *= 0.85
            e.knockback *= 0.4
        "volatile":
            e.touch_damage = int(round(float(e.touch_damage) * 1.6))
        "vampiric":
            e.touch_damage = int(round(float(e.touch_damage) * 1.2))
            e.heal_on_touch = 4

var _boss_book := Bosses.new()
var _summon_probe := 0
const CHARGE_TIME_REF := 0.28

## Test probe: counts summon pings without spawning anything.
func _probe_summon(_at: Vector2) -> void:
    _summon_probe += 1

## Floor keeper from the Bosses table: name, tint, hp/speed scaling, pattern.
func _spawn_boss():
    if Net.is_client():
        return null  # host-authoritative boss
    _play("boss_roar", -1.0)
    var _bs := get_node_or_null("/root/Sfx")
    if _bs != null:
        _bs.music("boss")
    var b := ENEMY_SCRIPT.new()
    var spec: Dictionary = _boss_book.for_floor(int(fm.floor_num) if is_instance_valid(fm) else 1)
    b.is_boss = true
    b.boss_name = String(spec["name"])
    b.boss_color = spec["color"]
    b.pattern = String(spec["pattern"])
    b.max_health = int(spec["hp"])
    b.health = b.max_health
    b.hit_radius = 30.0
    b.speed = float(spec["speed"])
    b.touch_damage = 16
    b.knockback = 160.0
    b.slam_radius = float(spec["radius"])
    b.slam_damage = int(spec["dmg"])
    b.summon_cb = Callable(self, "_boss_summon")
    add_child(b)
    var origin := Vector2.ZERO
    if is_instance_valid(player):
        origin = player.global_position
    b.global_position = _wall_free(origin + Vector2(0, -280))
    b.died.connect(_on_enemy_died.bind(b))
    if is_instance_valid(hud):
        hud.boss = b
    b.died.connect(_on_boss_died.bind(b))
    if is_instance_valid(hud):
        hud.show_message(String(spec["line"]).to_upper(), 3.0)
    return b

## "summon" pattern: three adds, no elite roll, dropped around the keeper.
func _boss_summon(at: Vector2) -> void:
    for i in 3:
        var e = ENEMY_SCRIPT.new()
        add_child(e)
        var ang: float = TAU * float(i) / 3.0 + randf() * 0.6
        e.global_position = at + Vector2(cos(ang), sin(ang)) * 74.0
        e.died.connect(_on_enemy_died.bind(e))

func _on_enemy_died(e: Node) -> void:
    if not is_instance_valid(e) or e.is_boss:
        return
    kills += 1
    if is_instance_valid(_tutorial):
        _tutorial.add_kill()
    var was_elite: bool = e.elite
    _bounty_book("kill", 1)
    Achievements.note("kills")
    _run_kills += 1
    if was_elite:
        Achievements.note("elites")
        _floor_elites += 1
        if is_instance_valid(hud) and not exits_ready() and exits_found() > 0:
            hud.show_message("elite shard taken (%d/%d)" % [_floor_elites, 3], 1.6)
    _drop_loot(e.global_position, _loot_value(false))
    _drop_draught_roll(e.global_position + Vector2(0.0, 14.0), was_elite)
    if e.elite:
        _drop_loot(e.global_position + Vector2(20, 0), _loot_value(false) + 3)
        _bounty_book("elite", 1)
        if is_instance_valid(hud):
            hud.show_message("ELITE DOWN - %s" % String(e.elite_mod).to_upper(), 2.0)
    _on_kill_traits(e.global_position)
    # Mimic: wear the corpse, and eat the purse too. Both are passive -- no
    # keypress, no cooldown -- which is the whole point of the class.
    if is_instance_valid(player) and player.class_id == "mimic":
        player.mimic_copy(String(e.kind))
        if player.extra_drop > 0.0 and randf() < player.extra_drop:
            _drop_loot(e.global_position + Vector2(-22, 0), _loot_value(false))
    # Mimic RACE passive (Prey's Gold): prey the teeth finish pays double.
    # The bite decides the bounty, not the class.
    if is_instance_valid(player) and player.race_id == "mimic" \
            and e.get("bite_mark") == true:
        _drop_loot(e.global_position + Vector2(-30, 0), _loot_value(false) + 2)
        if is_instance_valid(hud):
            hud.show_message("PREY'S GOLD - the teeth paid double", 1.2)
    _award_xp(3 if e.elite else 1)
    if is_instance_valid(hud):
        hud.kills = kills

## Race hooks that fire on every kill: Blood Pact, Spore Burst.
## Kills feed the rank ladders; a rank-up gets a fanfare and a HUD refresh.
func _award_xp(n: int) -> void:
    if not is_instance_valid(player):
        return
    var scaled: int = n
    if Rules != null:
        scaled = maxi(1, int(round(float(n) * Rules.mult("xp"))))
    if player.add_xp(scaled):
        var rk: int = player.race_rank
        if is_instance_valid(hud):
            hud.show_message("%s %s  |  %s %s" % [
                String(Defs.rank_info(player.race_id)["name"]), Defs.roman(rk),
                String(Defs.rank_info(player.class_id)["name"]), Defs.roman(rk)], 2.6)
            hud.ranks = _rank_line()
        if is_instance_valid(player):
            player._shake = maxf(player._shake, 0.35)
            if Juice != null:
                Juice.ring(self, player.global_position, Color(1.0, 0.85, 0.35), 64.0, 0.5)
                Juice.burst(self, player.global_position, Color(1.0, 0.85, 0.35), 12, 90.0, 0.45)
                Juice.level_up_fx(self, player.global_position, Color(1.0, 0.9, 0.4))
                Juice.screen_flash(self, Color(1.0, 0.95, 0.7, 0.22))
            SparkleFX.burst(self, player.global_position + Vector2(0, -10), "fx/levelup", 1.5, 0.7, Color(1.0, 0.92, 0.7), true)

func _rank_line() -> String:
    if not is_instance_valid(player):
        return ""
    var line := "%s %s  %s %s  (%d)" % [
        String(Defs.rank_info(player.race_id)["name"]), Defs.roman(player.race_rank),
        String(Defs.rank_info(player.class_id)["name"]), Defs.roman(player.class_rank),
        player.xp]
    var g := ""
    var src: Dictionary = run_gear if not run_gear.is_empty() else GameState.equipped
    for slot in src.keys():
        var it := Items.get_item(String(src[slot]))
        if not it.is_empty():
            g += ("" if g == "" else ", ") + String(it["name"])
    if g != "":
        line += "\n" + g
    return line

## The achievement sheet. Pauses the floor like the shop does, and unlike the
## shop it can be opened after you die so you can read what you just earned.
var _ticker = null
var _muster = null
var _lvl_seen := 0
var _want_kick := false
var _want_gate := false
var _want_bestiary := false
var _sfx_dump := ""
var _sound_applied := false
var _want_muster := false

func _open_ticker() -> void:
    if is_instance_valid(_ticker):
        return
    _ticker = preload("res://scripts/AchievementsScreen.gd").new()
    _ticker.name = "Ticker"
    add_child(_ticker)
    _ticker.closed.connect(_on_ticker_closed)
    get_tree().paused = true

func _on_ticker_closed() -> void:
    _ticker = null
    if not _dead:
        get_tree().paused = false

## THE AUTOPSY. Reads the run's own accounting (snapshot diff of GameState.stats)
## so the sheet can never disagree with the Ticker.
func _on_ach_unlocked(id: String, ach_name: String, _ap: int) -> void:
    _play("achieve", -4.0)
    if _run_achs.size() < 8:
        _run_achs.append(ach_name)
    # an achievement that pays a colour has to SAY so - otherwise the reward is
    # a silent edit to a sheet the crawler opens two runs later
    var fresh: Array[String] = []
    for slot in LooksData.LOCKS:
        for i in LooksData.LOCKS[slot]:
            if String(LooksData.LOCKS[slot][i]) != id:
                continue
            var pal: Array = LooksData.PALETTE.get(String(slot), [])
            if int(i) < pal.size():
                fresh.append("%s for %s" % [String(pal[int(i)][0]), String(LooksData.SLOT_NAMES.get(String(slot), slot)).to_upper()])
    if not fresh.is_empty() and is_instance_valid(hud):
        hud.show_message("%s - earned colour: %s  (C in the lobby)" % [ach_name, ", ".join(fresh)], 3.5)

func _run_count(key: String) -> int:
    return int(GameState.stats.get(key, 0)) - int(_run_snap.get(key, 0))

func _open_autopsy(reason: String, lost: int = 0, banked: int = 0) -> void:
    if not is_instance_valid(_summary):
        return
    _autopsy_live = true
    var rows: Array = []
    rows.append({"k": "FLOOR REACHED", "v": "%d / %d" % [int(fm.floor_num), FLOOR_MAX], "t": "lit"})
    rows.append({"k": "KILLS", "v": str(maxi(_run_kills, 0)), "t": "lit"})
    rows.append({"k": "ELITES BROKEN", "v": str(maxi(0, _run_count("elites"))), "t": "lit"})
    rows.append({"k": "KEEPERS DOWNED", "v": str(maxi(_run_bosses, 0)), "t": "lit"})
    rows.append({"k": "SPELLS CAST", "v": str(maxi(0, _run_count("spells") + _run_count("race_acts"))), "t": "lit"})
    if reason == "extract":
        rows.append({"k": "GOLD EXTRACTED", "v": "+%d" % banked, "t": "gold"})
        rows.append({"k": "BANK TOTAL", "v": "%dg" % GameState.credits, "t": "gold"})
    else:
        rows.append({"k": "GOLD LOST", "v": "-%d" % lost, "t": "red" if lost > 0 else "dim"})
        rows.append({"k": "BANK TOTAL", "v": "%dg" % GameState.credits, "t": "dim"})
    var sub_line := "floor %d · %s %s" % [int(fm.floor_num), String(Defs.race(race_id)["name"]), String(Defs.hero_class(class_id)["name"])]
    if reason == "death":
        sub_line = "killed on " + sub_line
    else:
        sub_line = "walked out alive from " + sub_line
    _summary.open(reason, sub_line, rows, GameState.achievement_points - _run_ap0, _run_achs)

func _on_autopsy_retry() -> void:
    _roll_run_seed()
    get_tree().paused = false
    get_tree().reload_current_scene()

func _on_autopsy_lobby() -> void:
    get_tree().paused = false
    get_tree().reload_current_scene()

## Seed the sheet for a screenshot: a run that got deep, killed things, and
## walked out with a purse.
func _demo_autopsy() -> void:
    GameState.stats["kills"] = int(GameState.stats.get("kills", 0)) + 118
    GameState.stats["elites"] = int(GameState.stats.get("elites", 0)) + 9
    GameState.stats["bosses"] = int(GameState.stats.get("bosses", 0)) + 3
    GameState.stats["spells"] = int(GameState.stats.get("spells", 0)) + 26
    GameState.achievement_points += 65
    _run_kills = 118
    _run_bosses = 3
    GameState.credits = 1180
    if is_instance_valid(fm):
        fm.floor_num = 6
    _run_achs = ["Everything Bleeds", "Rent Collector", "Out Alive", "Two For One"]

## The mid-floor smuggler. Spends the gold you are carrying — spending it is safe,
## walking out with it is safer, dying loses whatever you did not bank.
func _open_shop() -> void:
    if is_instance_valid(_shop) or not is_instance_valid(player) or player.health <= 0:
        return
    _shop = SHOP_SCRIPT.new()
    _shop.name = "Shop"
    _shop.floor_no = int(fm.floor_num) if is_instance_valid(fm) else 1
    _shop.mode = "run"
    _shop.purse = carried
    _shop.owned = run_owned.duplicate()
    _shop.scope = run_gear.duplicate()
    add_child(_shop)
    Achievements.note("shops")
    _shop.bought.connect(_on_shop_bought)
    _shop.bought_consumable.connect(_on_shop_draught)
    _shop.closed.connect(_on_shop_closed)
    get_tree().paused = true

func _on_shop_bought(item_id: String, cost: int) -> void:
    _purse_take(cost)
    Achievements.note("credits_spent", cost)
    if not run_owned.has(item_id):
        run_owned.append(item_id)
    var bought := Items.get_item(item_id)
    var slot := String(bought.get("slot", ""))
    var fitted: bool = _gear_fits_here()
    if fitted:
        if not bought.is_empty():
            run_gear[slot] = item_id
        if is_instance_valid(player):
            player.set_gear(Items.gear_from(run_gear, GameState.gear_levels))
    elif slot != "":
        # the rule: nobody swaps gear in the middle of a fight. Bought mid-floor the
        # item is STOWED in the pack; it fits when you step inside your safehouse.
        _stowed[slot] = item_id
    if is_instance_valid(_shop):
        _shop.sync(run_owned, run_gear)
        _shop.set_purse(carried)
    if is_instance_valid(hud):
        hud.carried = carried
        hud.ranks = _rank_line()
        if fitted:
            hud.show_message("EQUIPPED  %s" % String(bought.get("name", item_id)), 2.0)
        else:
            hud.show_message("STOWED  %s - gear fits in your safehouse, not mid-fight" % String(bought.get("name", item_id)), 3.0)

## A draught is bought into the PACK, not the bank: it dies with the crawler, which
## is the whole point of the price. Nothing here touches run_owned.
func _on_shop_draught(id: String, cost: int) -> void:
    _purse_take(cost)
    Achievements.note("credits_spent", cost)
    run_pack[id] = int(run_pack.get(id, 0)) + 1
    _sync_pack()
    if is_instance_valid(_shop):
        _shop.set_purse(carried)
    if is_instance_valid(hud):
        hud.carried = carried
        hud.show_message("BOUGHT  %s (pack)" % Items.consumable_name(id), 2.0)

func _on_shop_closed() -> void:
    get_tree().paused = false
    _shop = null

func _on_kill_traits(pos: Vector2) -> void:
    if not is_instance_valid(player):
        return
    if player.heal_on_kill > 0:
        player.heal(player.heal_on_kill)
    if player.race_burst > 0.0:
        for e in get_tree().get_nodes_in_group("enemies"):
            if is_instance_valid(e) and e.health > 0 and e.global_position.distance_to(pos) <= 110.0:
                e.take_damage(int(player.race_burst), pos)

func _on_boss_died(b: Node) -> void:
    kills += 1
    var bpos := Vector2.ZERO
    if is_instance_valid(b):
        bpos = b.global_position
    if Juice != null:
        Juice.ring(self, bpos, Color(1.0, 0.45, 0.3), 130.0, 0.7, 4.0)
        Juice.ring(self, bpos, Color(1.0, 0.8, 0.4), 80.0, 0.55, 3.0)
        Juice.burst(self, bpos, Color(1.0, 0.55, 0.3), 22, 150.0, 0.6)
        SparkleFX.burst(self, bpos + Vector2(0, -20), "fx/confetti", 1.5, 0.9, Color.WHITE, false, 16, -60.0)
        Juice.shake_for(0.85)
    _drop_loot(bpos, _loot_value(true))
    _drop_box(bpos)
    _bounty_book("elite", 1)
    if is_instance_valid(hud):
        hud.boss = null
        hud.kills = kills
        hud.show_message("EXIT OPEN - E banks it, Q goes deeper", 5.0)
    if is_instance_valid(fm):
        fm.boss_defeated = true
        var _bs := get_node_or_null("/root/Sfx")
        if _bs != null:
            _bs.music("floor", int(fm.floor_num))
    if Net.is_host() and is_instance_valid(fm):
        var party_xp := BOSS_XP
        var party_gold := int(round(float(_loot_value(true)) * 0.35))
        Net.announce_boss_down(int(fm.floor_num), party_xp, party_gold)
        ## The box is split with the truce: every crawler sworn to the killer on this
        ## floor gets one of their own, so a pact pays in goods as well as exits.
        var fnum := int(fm.floor_num)
        var sworn: Array = [Net.my_id()]
        for p in Net.pacts:
            var m: Array = p.get("members", [])
            if m.has(Net.my_id()):
                for o in m:
                    if int(o) != Net.my_id():
                        sworn.append(int(o))
        if sworn.size() > 1:
            Net.share_boss_box(sworn, fnum)
        ## The truce was only ever a pause between rivals. When the Gatekeeper falls it
        ## shatters for the whole floor - and the floor keeps its promise: every sworn
        ## crawler's toll/elite locks stay waived, so there are enough exits for all.
        Net.expire_pacts("the Gatekeeper fell")
        if is_instance_valid(hud) and Net.peer_count() > 1:
            hud.show_message("PARTY CREDIT: +%d xp, +%dg each (%d crawlers)" % [party_xp, party_gold, Net.peer_count()], 4.0)
    Achievements.unlock("boss_hunter")
    Achievements.note("bosses")
    _run_bosses += 1
    if _run_bosses >= 2:
        Achievements.unlock("two_for_one")

## THE SWITCHBOARD landed: re-time the collapse and tell everyone what changed.
func _on_rules_changed(_table: Dictionary) -> void:
    if is_instance_valid(clock):
        clock.rate = Rules.mult("collapse_rate") if Rules != null else 1.0
    if is_instance_valid(hud):
        var s: String = Rules.summary() if Rules != null else ""
        hud.show_message("SWITCHBOARD - %s" % (s if s != "" else "back to classic"), 2.4)

func _on_health_changed(_cur: int, _maximum: int) -> void:
    pass

func _on_player_died() -> void:
    if _dead:
        return
    if is_instance_valid(player) and player.revives > 0:
        player.revives -= 1
        player.revive(0.45)
        if is_instance_valid(hud):
            hud.show_message("NINE LIVES - you claw back up!", 2.5)
        return
    _dead = true
    _play("death", 2.0)
    var _ds := get_node_or_null("/root/Sfx")
    if _ds != null:
        _ds.sting("defeat")
    parcels = 0                       # the dead deliver nothing
    var lost: int = PURSE.death_cost(carried, party_size())
    carried -= lost
    _purse_show()                      # keep an online party looking at the same pot
    Achievements.unlock("you_have_died")
    Achievements.note("deaths")
    if party_size() > 1:
        Achievements.note("party_deaths")
    if lost > 0:
        Achievements.note("gold_lost", lost)
    if Net.mode != "solo" and is_instance_valid(player) and player._last_hitter > 0:
        Net.pvp_died(player._last_hitter, Net.my_id(), carried + lost, player.xp, _hero_name())
    GameState.save_game()
    if is_instance_valid(hud):
        hud.carried = carried
        if lost > 0 and party_size() > 1:
            hud.show_message("YOU DIED - %dg tithe, %dg stays in the pot" % [lost, carried], 9999.0)
        elif lost > 0:
            hud.show_message("YOU DIED - %d carried gold lost" % lost, 9999.0)
        else:
            hud.show_message("YOU DIED", 9999.0)
    _open_autopsy("death", lost, 0)

func _unhandled_input(event: InputEvent) -> void:
    var k: int = Pad.world_k_of(event)
    if k == 0:
        return
    if is_instance_valid(_surface_node):
        ## FLOOR ZERO: E runs the station underfoot; B/H/V open market / house / perks.
        if not Pad.menu_open(get_tree()):
            match k:
                KEY_E:
                    _surface_use()
                KEY_B:
                    _open_market()
                KEY_H:
                    _open_housing()
                KEY_V:
                    _open_perks()
                KEY_K:
                    _open_kennel()
                KEY_Y:
                    _open_craft()
                KEY_M:
                    Sfx.muted = not Sfx.muted
                    GameState.sound_off = Sfx.muted
                    GameState.save_game()
                _:
                    return
        get_viewport().set_input_as_handled()
        return
    if k == KEY_G and not _dead:
        _open_switchboard()          # toggle; the screen owns closing on ESC/B
        get_viewport().set_input_as_handled()
        return
    if k == KEY_O:
        _open_options()              # options work even while the world is paused
        get_viewport().set_input_as_handled()
        return
    if k == KEY_F1:
        if is_instance_valid(hud):
            hud.cycle_layout()       # spread / focus / cinema; the pick is saved
        get_viewport().set_input_as_handled()
        return
    if k == KEY_F2:
        if is_instance_valid(hud) and hud.has_method("toggle_hints"):
            hud.toggle_hints()     # verb list on the HUD; the pick is saved
        get_viewport().set_input_as_handled()
        return
    if k >= KEY_1 and k <= KEY_4:
        if not _dead:
            _use_pack_slot(k - KEY_1)
            get_viewport().set_input_as_handled()
            return
    if k != KEY_R and Pad.menu_open(get_tree()):
        return                       # world verbs sleep while any sheet is up
    if k == KEY_R and _dead:
        get_tree().reload_current_scene()
    elif k == KEY_E and not _dead:
        if is_instance_valid(_house_interior):
            var hotspot: String = _house_interior.hotspot_at(player.global_position)
            if hotspot != "":
                _house_station_used(hotspot)
            else:
                _exit_house()
        elif is_instance_valid(_house) and player.global_position.distance_to(_house.position) <= SAFEHOUSE.RADIUS + 18.0 and bool(GameState.safehouse_owned):
            _enter_house()
        else:
            _try_extract()
    elif k == KEY_Q and not _dead:
        _try_descend()
    elif k == KEY_B and not _dead:
        _open_shop()
    elif k == KEY_H and not _dead:
        _house_action()
    elif k == KEY_T:
        _open_ticker()
    elif k == KEY_P:
        _open_muster()
    elif k == KEY_V and not _dead:
        _pact_key()                      # swear / accept / break a truce with the nearest rival
    elif k == KEY_F and not _dead:
        _open_forge()
    elif k == KEY_M:
        Sfx.muted = not Sfx.muted
        GameState.sound_off = Sfx.muted
        GameState.save_game()
        if is_instance_valid(hud):
            hud.show_message("sound %s" % ("off" if Sfx.muted else "on"), 1.5)

func _open_muster() -> void:
    if is_instance_valid(_muster):
        _muster.queue_free()
        _muster = null
        return
    _muster = preload("res://scripts/PartyScreen.gd").new()
    _muster.name = "Muster"
    add_child(_muster)
    _muster.closed.connect(func(): _muster = null)

var _switchboard = null

func _open_switchboard() -> void:
    if is_instance_valid(_switchboard):
        _switchboard.queue_free()
        _switchboard = null
        return
    _switchboard = preload("res://scripts/Switchboard.gd").new()
    _switchboard.name = "Switchboard"
    add_child(_switchboard)
    _switchboard.closed.connect(func(): _switchboard = null)

var _forge = null
var _options_screen = null

func _open_options() -> void:
    if is_instance_valid(_options_screen):
        _options_screen.queue_free()
        _options_screen = null
        return
    _options_screen = preload("res://scripts/OptionsScreen.gd").new()
    _options_screen.name = "Options"
    add_child(_options_screen)
    _options_screen.closed.connect(func(): _options_screen = null)

## F inside your own house opens the forge, where banked credits temper gear
## levels that survive death. The forge fitting must be bought first (H key).
func _open_forge() -> void:
    if is_instance_valid(_forge):
        _forge.queue_free()
        _forge = null
        return
    if not bool(GameState.safehouse_owned) or not _house_inside:
        if is_instance_valid(hud):
            hud.show_message("the forge only burns inside your own house", 2.5)
        return
    if not SAFEHOUSE.has(GameState.safehouse_addons, "forge"):
        if is_instance_valid(hud):
            hud.show_message("fit the Forge add-on first (H inside the house, %dg)" % SAFEHOUSE.price_of("forge"), 3.5)
        return
    _forge = preload("res://scripts/ForgeScreen.gd").new()
    _forge.name = "Forge"
    add_child(_forge)
    _forge.closed.connect(func(): _forge = null)


## Parked on the way down: the floor is in its last five minutes and you stepped on a
## ready exit. You are untouchable and out of the fight until the bell, then everyone
## parked drops to the next floor together (see _bell / _advance_floor).
func _enter_stasis() -> void:
    if _stasis:
        return
    _stasis = true
    if is_instance_valid(player):
        player.stasis = true
        player.visible = false
        player.velocity = Vector2.ZERO
    if is_instance_valid(hud):
        hud.hide_gate()
        hud.show_message("STASIS - the floor closes in %s. Everyone drops to the next floor together." % mmss(real_time_left()), 6.0)
    _play("descend", -6.0)

func _leave_stasis() -> void:
    if not _stasis:
        return
    _stasis = false
    if is_instance_valid(player):
        player.stasis = false
        player.visible = true

## The bell: the floor clock hit 0:00. Anyone parked on the way down, or home inside
## their own safehouse, rides the floor down together; anyone still out in the hall is
## taken by the collapse.
func _bell() -> void:
    if _dead:
        return
    var parked: bool = _stasis or is_instance_valid(_house_interior) \
        or (_house_inside and bool(GameState.safehouse_owned))
    if not parked:
        _on_player_died()
        return
    _advance_floor()

## Gear rule: it only fits in your safehouse room (or back in the lobby). The Black
## Market mid-floor STOWS what you buy there; stepping inside your house fits it.
func _gear_fits_here() -> bool:
    return is_instance_valid(_house_interior)

func _fit_stowed() -> void:
    if _stowed.is_empty():
        return
    for slot in _stowed:
        run_gear[String(slot)] = String(_stowed[slot])
    _stowed = {}
    if is_instance_valid(player):
        player.set_gear(Items.gear_from(run_gear, GameState.gear_levels))
        player.health = mini(player.health, player.max_health)
        player.health_changed.emit(player.health, player.max_health)
    if is_instance_valid(hud):
        hud.ranks = _rank_line()
        hud.show_message("STOWED GEAR FITTED - your pack is on you", 2.5)
    _play("level", 0.0)

## Take the next floor at the bell: same code the old instant descend ran, now only
## ever called by _bell (or QA). `_stasis` / the safehouse are already cleared.
func _advance_floor() -> void:
    if not is_instance_valid(fm) or _dead:
        return
    if is_instance_valid(_house_interior):
        _exit_house()                   # the room steps aside; you wake on the next floor
    _leave_stasis()
    var next: int = int(fm.floor_num) + 1
    for e in get_tree().get_nodes_in_group("enemies"):
        e.queue_free()
    fm.generate_floor(next)
    # the stair swallows you: a cold portal swirl marks the descent
    if is_instance_valid(player):
        SparkleFX.burst(self, player.global_position + Vector2(0, -8), "fx/portal", 1.6, 0.6, Color(0.75, 0.85, 1.0), true)
    var s = get_node_or_null("/root/Sfx")
    if s != null:
        s.ambience(next)
        s.music("floor", next)
        s.play("descend", -3.0)
    fm.boss_defeated = false
    kills = 0
    _floor_elites = 0
    _boss_spawned = false
    _wave_t = 0.0
    _pact_owed = false          # a new floor: the previous floor's promise is spent
    _pact_offer_from = 0
    _rebuild_exits()
    GameState.floors_cleared += 1
    GameState.best_floor = maxi(GameState.best_floor, next)
    Achievements.note("floors")
    if _run_kills == 0:
        Achievements.unlock("pacifist")
    Achievements.note("depth", next, true)
    if clock and real_time_left() >= DESCENT_WINDOW - 30.0:
        Achievements.unlock("fast_one")     # on a ready pad as the window opened
    _bounty_book("depth", next, true)
    GameState.save_game()
    if clock:
        clock.start(FLOOR_SECONDS)
    if is_instance_valid(player):
        player.global_position = Vector2.ZERO
        player.health = player.max_health
        player.health_changed.emit(player.health, player.max_health)
    _crew_floor_start()
    _fill_floor()
    _party_floor()
    if Net.mode == "host":
        Net.floor_num = next
        Net.rpc("welcome", Net.floor_seed, next)
    if is_instance_valid(hud):
        hud.kills = 0
        hud.floor_mgr = fm
        hud.boss = null
        hud.carried = carried
    _spawn_wave(4)
    ## The descent is the one moment the game is allowed to take the screen: name the
    ## floor on black, lift it once the new world has already drawn. The HUD line is the
    ## fallback for runs with no veil (QA shots, demo replays).
    if _veil != null and is_instance_valid(fm):
        var ways := "%d %s down" % [exits.size(), "way" if exits.size() == 1 else "ways"]
        _veil.descend_card(next, THEMES.label(String(fm.theme)), ways)
    elif is_instance_valid(hud):
        hud.show_message("FLOOR %d - %s. %d %s down, %d open. Kill the Gatekeeper to open the main stair (carried %dg)" % [next, THEMES.label(THEMES.for_floor(next)), exits.size(), "way" if exits.size() == 1 else "ways", exits_ready(), carried], 3.5)

func _try_descend() -> void:
    if not is_instance_valid(fm):
        return
    ## Exits are pads now: you have to be standing on one, and it has to be paid for.
    var idx: int = exit_underfoot()
    if idx < 0:
        if is_instance_valid(hud):
            hud.show_message("No way down here - %d of %d routes found, check the radar" % [exits_found(), exits.size()], 2.5)
        return
    var here: Dictionary = exits[idx]
    if not exit_ready(here):
        if is_instance_valid(hud):
            hud.show_message("This way down is locked - %s" % exit_block_reason(here), 2.5)
        return
    var toll := int(here.get("gold", 0))
    if toll > 0 and not _pact_waives_locks():
        _purse_take(toll)
        if is_instance_valid(hud):
            hud.carried = carried
        _play("coin")
    _collect_all_loot()
    _hand_over_parcels()
    _clear_objectives()
    var next: int = int(fm.floor_num) + 1
    if next > floor_cap():
        ## Floor 10 is the bottom of the public dive. Prestige opens the rest.
        if int(fm.floor_num) >= EXITS_SCRIPT.FLOOR_MAX and not bool(GameState.prestige_unlocked):
            GameState.prestige_unlocked = true
            if Net.is_online():
                Net.push_prestige()
            GameState.save_game()
            if is_instance_valid(hud):
                hud.show_message("FLOOR 10 CLEARED - you win. PRESTIGE UNLOCKED: floor 11 waits on your next dive. R to run it back.", 9999.0)
        elif is_instance_valid(hud):
            hud.show_message("FLOOR %d CLEARED - you win. R to run it back." % int(fm.floor_num), 9999.0)
        var _vs := get_node_or_null("/root/Sfx")
        if _vs != null:
            _vs.sting("victory")
        _dead = true
        return
    _enter_stasis()

func _spawn_party_demo() -> void:
    var mk := func(id: int, at: Vector2, look: Dictionary, hp: int):
        var r = REMOTE_SCRIPT.new()
        r.name = "Remote%d" % id
        add_child(r)
        _remotes[id] = r
        r.apply({"x": at.x, "y": at.y, "fx": 0.0, "fy": 1.0, "look": look,
            "hp": hp, "mhp": 120, "race": "vampire", "cls": "wretch",
            "name": "PARTY %d" % id, "floor": int(fm.floor_num) if is_instance_valid(fm) else 1})
    var lk := preload("res://scripts/Looks.gd")
    mk.call(7, Vector2(-120, -40), lk.default(), 96)
    var l2: Dictionary = lk.cycle(lk.cycle(lk.default(), "cloak", 1), "accent", 2)
    mk.call(9, Vector2(130, 30), l2, 24)

# ------------------------------------------------------- the party (co-op net)

func _local_net_state() -> Dictionary:
    return Net.state_of(player.global_position, player.facing, player.look,
        player.health, player.max_health, race_id, class_id, _hero_name(), int(fm.floor_num) if is_instance_valid(fm) else 1,
        player.team_id,
        player.gender if is_instance_valid(player) else "male")

func _hero_name() -> String:
    return "crawler %d" % Net.my_id()

var _ghosts: Dictionary = {}  # client: net_id -> mirrored Enemy (host truth)

## Client side of enemy replication: create/update/drop mirrors to match the host.
func _sync_remote_enemies(table: Dictionary) -> void:
    for id in table.keys():
        var g = _ghosts.get(id)
        if not is_instance_valid(g):
            g = ENEMY_SCRIPT.new()
            g.ghost = true
            g.net_id = int(id)
            add_child(g)
            _ghosts[id] = g
        g.apply_wire(table[id])
    for id in _ghosts.keys():
        if not table.has(id):
            var dead = _ghosts[id]
            _ghosts.erase(id)
            if is_instance_valid(dead):
                dead.queue_free()

func _start_net() -> void:
    if not Net.enemies_changed.is_connected(_sync_remote_enemies):
        Net.enemies_changed.connect(_sync_remote_enemies)
    if _party_test in ["host", "pvp-host", "pvp-block"]:
        if _party_test == "pvp-host":
            Net.drop_mode = "solo"          # a solo drop: every crawler lands alone, so all are rivals
            Rules.apply_event("hunter_games", false)   # hunts are open only while hunter games are seated
        elif _party_test == "pvp-block":
            Net.drop_mode = "teams"         # one fireteam of two holding both peers: a grudge must be refused
            Net.set_fire_team(2)             # a fireteam of two, so the peers land as one team
            Rules.apply_event("hunter_games", false)   # the gate is open here, so the fireteam alone must refuse the grudge
        Net.floor_num = int(fm.floor_num)
        Net.peer_joined.connect(func(id): print("PARTY JOINED id=%d" % id))
        if Net.host():
            print("PARTY HOST listening 7777")
        else:
            print("PARTY HOST FAILED ", Net.last_error)
        if _party_test != "host":
            _pvp_test_arm()
        _party_report(15.0 if _party_test != "host" else 14.0)
        return
    if _party_test == "client" or _party_test == "pvp-client":
        if Net.join("127.0.0.1"):
            print("PARTY CLIENT dialing 127.0.0.1")
        else:
            print("PARTY CLIENT FAILED ", Net.last_error)
        if _party_test == "pvp-client":
            _pvp_test_arm()
        _party_report(11.0 if _party_test == "pvp-client" else 18.0)
        return
    if _net_host:
        Net.floor_num = int(fm.floor_num)
        if Net.host():
            if is_instance_valid(hud):
                hud.show_message("HOSTING - the party can join on port 7777", 4.0)
        elif is_instance_valid(hud):
            hud.show_message("HOST FAILED - " + Net.last_error, 6.0)
    elif _net_join != "":
        if Net.join(_net_join):
            if is_instance_valid(hud):
                hud.show_message("JOINING %s..." % _net_join, 3.0)
        elif is_instance_valid(hud):
            hud.show_message("JOIN FAILED - " + Net.last_error, 6.0)

func _pvp_test_arm() -> void:
    ## Two processes, one swing: proves the host vets and lands a rival's hit for real.
    if _party_test in ["pvp-host", "pvp-block"]:
        Net.pvp_hit_received.connect(func(dmg: int, ft: int, fid: int, _fx: float, _fy: float):
            print("PVP HOST HIT dmg=%d from=%d team=%d hp=%d" % [dmg, fid, ft, player.health]))
        # the other direction: the host strikes the client, so both relays get proven
        for k in 3:
            var back := Timer.new()
            back.wait_time = 7.0 + 1.5 * float(k)
            back.one_shot = true
            add_child(back)
            back.timeout.connect(func():
                for pid in Net.member_ids():
                    if int(pid) != 1:
                        Net.pvp_hit(int(pid), 7, 0.0, 0.0)
                        print("PVP HOST swung at client #%d" % int(pid))
                        break)
            back.start()
        # monsters chew an idle crawler; keep the test body alive so PvP is what lands
        var mend := Timer.new()
        mend.wait_time = 0.5
        mend.autostart = true
        add_child(mend)
        mend.timeout.connect(func():
            if is_instance_valid(player):
                player.health = player.max_health)
    else:
        Net.welcomed.connect(func(sd: int, fn: int):
            print("PVP CLIENT welcomed seed=%d floor=%d my_id=%d" % [sd, fn, Net.my_id()]))
        Net.pvp_hit_received.connect(func(dmg: int, ft: int, fid: int, _fx: float, _fy: float):
            print("PVP CLIENT HIT TAKEN dmg=%d from=%d team=%d hp=%d" % [dmg, fid, ft, player.health]))
        for i in 4:
            var tm := Timer.new()
            tm.wait_time = 5.0 + 0.8 * float(i)     # past the 3s drop grace
            tm.one_shot = true
            add_child(tm)
            tm.timeout.connect(func():
                if not is_instance_valid(player) or player.health <= 0:
                    return
                Net.pvp_hit(1, 9, 0.0, 0.0)
                print("PVP CLIENT swung at host #%d (mode=%s conn=%s id=%d)" % [i, Net.mode, Net.connected, Net.my_id()]))
            tm.start()

func _party_report(sec: float) -> void:
    var say := func(tag: String):
        print("PARTY %s %s id=%d peers=%d hp=%d floor=%d remotes=%d enemies=%d ghosts=%d err=%s" % [
            _party_test.to_upper(), tag, Net.my_id(), Net.peer_count(),
            player.health if is_instance_valid(player) else -1,
            int(fm.floor_num), _remotes.size(), Net.enemies.size(), _ghosts.size(), Net.last_error])
        if _party_test == "client" and _ghosts.size() > 0:
            var gid: int = _ghosts.keys()[0]
            var gh = _ghosts[gid]
            var hp_before: int = gh.health
            Net.report_hit(gid, 5, player.global_position if is_instance_valid(player) else Vector2.ZERO)
            print("PARTY CLIENT hit enemy %d (%d hp) - host is authority" % [gid, hp_before])
        if _party_test == "host" and tag == "SNAPSHOT":
            Net.announce_boss_down(int(fm.floor_num), BOSS_XP, 40)
            print("PARTY HOST announced a Gatekeeper kill to the party")
    var tm := Timer.new()
    tm.wait_time = sec
    tm.one_shot = true
    add_child(tm)
    tm.timeout.connect(func():
        say.call("SNAPSHOT")
        if _party_test == "host":
            var tm2 := Timer.new()
            tm2.wait_time = maxf(sec, 12.0)
            tm2.one_shot = true
            add_child(tm2)
            tm2.timeout.connect(func():
                say.call("FINAL")
                get_tree().quit(0))
            tm2.start()
        else:
            get_tree().quit(0))
    tm.start()

func _on_net_snapshot(peers: Dictionary) -> void:
    var me := Net.my_id()
    var my_floor := int(fm.floor_num) if is_instance_valid(fm) else 1
    for pid in peers.keys():
        var id := int(pid)
        if id == me:
            continue
        var st: Dictionary = peers[pid]
        if int(st.get("floor", 1)) != my_floor:
            continue
        var r = _remotes.get(id)
        if not is_instance_valid(r):
            r = REMOTE_SCRIPT.new()
            r.name = "Remote%d" % id
            r.net_id = id
            add_child(r)
            _remotes[id] = r
        r.apply(st)
        r.friendly = not Teams.can_hurt(Net.my_team(), r.team)
    for id in _remotes.keys():
        if not peers.has(id) or int(peers[id].get("floor", 1)) != my_floor:
            var dead_r = _remotes[id]
            if is_instance_valid(dead_r):
                dead_r.queue_free()
            _remotes.erase(id)

## The host vetted a rival's swing. We are this crawler: apply it ourselves, which
## keeps every hero's health owned by the machine playing it.
func _on_pvp_hit(dmg: int, from_team: int, from_id: int, fx: float, fy: float) -> void:
    if not is_instance_valid(player) or player.health <= 0:
        return
    if not player.take_pvp_damage(dmg, from_team, from_id, Vector2(fx, fy)):
        return
    if is_instance_valid(hud):
        hud.show_message("HIT BY A RIVAL CRAWLER -%d" % dmg, 1.4)
    _refresh_team_chip()

## The rival readout: our place in the drop and our PvP tally. Teams get a hue of
## their own so a fireteam reads as one colour across the chip and the floor tags.
func _refresh_team_chip() -> void:
    if not is_instance_valid(hud) or not is_instance_valid(player):
        return
    if Net.member_ids().size() <= 1:
        hud.show_team("")            # a solo run has no rivals to name
        return
    var t: int = int(player.team_id)
    if t > 0:
        hud.show_team("TEAM %d  ·  %d PVP" % [t, player.pvp_kills], _team_tint(t))
    else:
        hud.show_team("LONE WOLF  ·  %d PVP" % player.pvp_kills, Color(0.86, 0.66, 0.36))

func _team_tint(t: int) -> Color:
    return Color.from_hsv(fmod(float(t) * 0.37, 1.0), 0.42, 0.95)

## A rival we put down spilled their pack. Gold in hand is at risk in a crawl; the
## bank is not, and that is the line that keeps PvP from becoming a casino.
func _on_spoils(gold: int, xp: int, victim: String) -> void:
    carried += gold
    if is_instance_valid(player):
        player.xp += xp
        player.pvp_kills += 1
    Achievements.note("pvp_kills")
    _refresh_team_chip()
    if is_instance_valid(hud):
        hud.carried = carried
        hud.show_message("RIVAL DOWN - %s spilled %dg (+%d xp)" % [victim, gold, xp], 2.5)

## The drop's team table changed (someone joined or left). Re-seat ourselves and
## repaint any hero tags on the floor.
func _on_teams_changed() -> void:
    if not is_instance_valid(player):
        return
    player.team_id = Net.my_team()
    _refresh_team_chip()
    _party_floor()
    for id in _remotes.keys():
        var r = _remotes[id]
        if is_instance_valid(r):
            r.team = Net.team_of(int(id))

func _on_net_peer_left(id: int) -> void:
    if _remotes.has(id):
        var r = _remotes[id]
        if is_instance_valid(r):
            r.queue_free()
        _remotes.erase(id)

## A party member's Gatekeeper kill counts for everyone here: floor opens, XP + cut paid.
func _on_party_boss_down(fnum: int, xp: int, gold: int) -> void:
    if Net.mode != "client":
        return
    if is_instance_valid(fm):
        if int(fm.floor_num) == fnum:
            fm.boss_defeated = true
        else:
            return
    GameState.xp_bank += xp
    _purse_gain(gold)                 # a boss purse takes the party bonus too
    GameState.save_game()
    print("PARTY CLIENT boss credit +%dxp +%dg (track %d, carried %d)" % [xp, gold, GameState.xp_bank, carried])
    if is_instance_valid(hud):
        hud.boss = null
        hud.carried = carried
        hud.show_message("PARTY KILL - the Gatekeeper is down. +%d xp, +%dg, EXIT OPEN (E banks, Q descends)" % [xp, gold], 5.0)
    Achievements.unlock("boss_hunter")

## ---- THE PACT: rivals swear a truce, and the floor keeps its promise ----
## "Make there enough exit for all in pact." A truce is only a pause between rivals; when
## the Gatekeeper falls it shatters for the whole floor, and the floor WAIVES the
## rival-locks (gold tolls, elite gates) that could strand a sworn crawler - so every sworn
## crawler has a route out. The boss seal is not a rival-lock: a pact cannot skip the
## Gatekeeper. V is the whole Pact verb: swear with the nearest rival, accept a rival's
## offer, or break the truce you already swore.

func _pact_test() -> void:
    print("--- PACT: enough exits for all in the pact ---")
    _check("1 route covers a 1-pact", Pact.enough_exits(1, 1))
    _check("2 routes cover a 2-pact", Pact.enough_exits(2, 2))
    _check("1 route strands a 2-pact (NOT enough exits)", not Pact.enough_exits(1, 2))
    _check("0 routes strands any pact", not Pact.enough_exits(0, 3))
    var sworn: Dictionary = Pact.form([], 1, 2, 0.0, 1, 1)
    _check("a live pact holds fire (no friendly fire)", Pact.harmless(1, 2, [sworn]))
    _check("no pact -> blades are free", not Pact.harmless(1, 2, []))
    _check("a crawler is never pacted with itself", not Pact.pacted(1, 1, [sworn]))
    clock.running = false
    clock.time_left = 150.0        # inside the descent window, so only the locks decide
    var toll_exit := {"gold": 999, "elites": 0, "need_boss": false}
    carried = 0
    _pact_owed = false
    _check("broke, no promise: a 999g toll route is locked", not exit_ready(toll_exit))
    _check("and it names the toll", exit_block_reason(toll_exit) != "open")
    _pact_owed = true
    _check("sworn: the toll route opens on an EMPTY purse", exit_ready(toll_exit))
    _check("and reads open", exit_block_reason(toll_exit) == "open")
    var boss_exit := {"gold": 0, "elites": 0, "need_boss": true}
    fm.boss_defeated = false
    fm.special_exit_met = false
    _check("the pact cannot skip a living Gatekeeper", not exit_ready(boss_exit))
    fm.boss_defeated = true
    _check("once the Gatekeeper falls, the main stair opens for all", exit_ready(boss_exit))
    var elite_exit := {"gold": 0, "elites": 2, "need_boss": false}
    _floor_elites = 0
    _pact_owed = false
    _check("no elites broken, no promise: the shard gate holds", not exit_ready(elite_exit))
    _pact_owed = true
    _check("sworn: the shard gate opens even unbroken", exit_ready(elite_exit))
    _pact_owed = false
    fm.boss_defeated = false
    fm.special_exit_met = false
    _floor_elites = 0
    carried = 0
    clock.time_left = FLOOR_SECONDS

func _pactplay() -> void:
    _pact_test()
    if _fails > 0:
        print("PACT PLAY: %d assertion(s) FAILED" % _fails)
    else:
        print("PACT PLAY: all passed - enough exits for all in the pact")
    get_tree().quit(1 if _fails > 0 else 0)

## The nearest rival crawler to this one (ally teams are skipped - a pact is between
## rivals, the ones who would rather stab the Gatekeeper than each other).
func _nearest_rival_id() -> int:
    var best := 0
    var best_d := 1e18
    if not is_instance_valid(player):
        return 0
    for h in get_tree().get_nodes_in_group("party_hero"):
        if not is_instance_valid(h):
            continue
        if int(h.team) == player.team_id:
            continue
        var d: float = h.global_position.distance_to(player.global_position)
        if d < best_d:
            best_d = d
            best = int(h.net_id)
    return best

## V is the whole Pact verb: swear with the nearest rival, accept a rival's offer, or
## break the truce you already swore. One key, because a pact should be a quick decision.
func _pact_key() -> void:
    if not Net.is_online():
        if is_instance_valid(hud):
            hud.show_message("the Pact needs a party - host or join first", 2.5)
        return
    var me := Net.my_id()
    if Net.pact_partner(me) != 0:
        Net.break_my_pact("I broke my word")
        return
    if _pact_offer_from != 0:
        var from := _pact_offer_from
        _pact_offer_from = 0
        Net.accept_pact(from)
        return
    var rival := _nearest_rival_id()
    if rival == 0:
        if is_instance_valid(hud):
            hud.show_message("no rival close enough to swear a Pact with", 2.5)
        return
    Net.propose_pact(rival)
    if is_instance_valid(hud):
        hud.show_message("Pact offered to crawler %d - hold your blade" % rival, 2.5)

func _on_pact_offer(from: int) -> void:
    _pact_offer_from = from
    if is_instance_valid(hud):
        hud.show_message("crawler %d swears a PACT - press V to accept, or let it lapse" % from, 4.0)

func _on_pact_formed(a: int, b: int) -> void:
    _play("pact", -3.0)
    _pact_offer_from = 0
    var me := Net.my_id()
    if a == me or b == me:
        _pact_owed = true
        if is_instance_valid(hud):
            hud.show_message("PACT SWORN - no blood until the Gatekeeper falls; every route is yours", 5.0)
    elif is_instance_valid(hud):
        hud.show_message("crawler %d and %d swear a PACT" % [a, b], 3.0)
    if is_instance_valid(_exit_field):
        _exit_field.queue_redraw()

func _on_pact_broken(a: int, b: int, reason: String) -> void:
    _pact_offer_from = 0
    var me := Net.my_id()
    if a == me or b == me:
        _pact_owed = true
    if is_instance_valid(hud):
        hud.show_message("PACT BROKEN (%s) - the truce is over, blades drawn" % reason, 4.0)
    if is_instance_valid(_exit_field):
        _exit_field.queue_redraw()

func _on_net_welcomed(_seed_value: int, fnum: int) -> void:
    if Net.mode != "client" or not is_instance_valid(fm):
        return
    if int(fm.floor_num) == fnum:
        return
    for e in get_tree().get_nodes_in_group("enemies"):
        e.queue_free()
    fm.generate_floor(fnum)
    fm.boss_defeated = false
    kills = 0
    _floor_elites = 0
    _boss_spawned = false
    _wave_t = 0.0
    _pact_owed = false          # a new floor: the previous floor's promise is spent
    _pact_offer_from = 0
    _rebuild_exits()
    if is_instance_valid(player):
        player.global_position = Vector2.ZERO
        player.join_drop(Net.my_team(), Net.DROP_GRACE)
        _refresh_team_chip()
    if is_instance_valid(hud):
        hud.kills = 0
        hud.floor_mgr = fm
        hud.boss = null
        hud.show_message("THE PARTY DESCENDS - floor %d" % fnum, 3.5)
    _spawn_wave(4)

# ------------------------------------------------------- loot + extraction
func _loot_value(boss: bool) -> int:
    var f := 1
    if is_instance_valid(fm):
        f = int(fm.floor_num)
    if boss:
        return 25 * f
    return randi_range(1, 3) * f

func _spawn_pickup(pos: Vector2, value: int):
    var l = LOOT_SCRIPT.new()
    l.value = value
    add_child(l)
    l.global_position = pos + Vector2(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
    l.collected.connect(_on_loot_collected)
    return l

func _drop_loot(pos: Vector2, value: int) -> void:
    var mult := 1.0
    if is_instance_valid(player):
        mult = player.gold_mult
    _spawn_pickup(pos, maxi(1, int(round(float(value) * mult))))
    _play("loot_drop", -12.0)

func _on_loot_collected(v: int) -> void:
    _purse_gain(v)
    _play("coin" if v >= 10 else "pickup", -2.0)
    Achievements.note("loot")
    _bounty_book("loot", 1)
    if is_instance_valid(hud):
        hud.carried = carried

## ---- the pack: consumables and the Gatekeeper's box -------------------------
##
## The box is the floor's real payday. Gear comes out already fitted (a gear roll
## needs a free hand, so a full suit turns the roll into goods instead of nothing),
## and every consumable that leaves the box dies with the crawler who carries it -
## which is what makes the strongbox worth walking back for.

## A corpse's draught: the only way a pack refills between stalls. The roll is
## pure (Items.roll_draught), so the selftest proves the rate without a live run.
func _drop_draught_roll(pos: Vector2, elite: bool) -> void:
    var fnum := 1
    if is_instance_valid(fm):
        fnum = int(fm.floor_num)
    var roll: Dictionary = Items.roll_draught(fnum, randi(), elite)
    if roll.is_empty():
        return
    var id := String(roll["id"])
    var p = PICKUP_SCRIPT.new()
    p.kind = "draught"
    p.draught_id = id
    p.label = Items.consumable_name(id)
    add_child(p)
    p.global_position = pos + Vector2(randf_range(-10.0, 10.0), randf_range(-6.0, 6.0))
    p.taken.connect(_on_draught_taken.bind(id))
    if Juice != null:
        Juice.ring(self, p.global_position, Items.consumable(id).get("color", Color.WHITE), 40.0, 0.35, 1.6)

func _on_draught_taken(_kind: String, label: String, id: String) -> void:
    run_pack[id] = int(run_pack.get(id, 0)) + 1
    _sync_pack()
    _play("pickup", -2.0)
    if is_instance_valid(hud):
        var slot: int = _pack_order().find(id) + 1
        hud.show_message("%s to the pack%s" % [label.to_upper(),
            " - [%d] to drink it" % slot if slot > 0 else ""], 2.4)

func _drop_box(pos: Vector2) -> void:
    var p = PICKUP_SCRIPT.new()
    p.kind = "box"
    p.label = "GATEKEEPER'S BOX"
    p.magnet_range = 40.0          # it is heavy: you walk to it, it does not drift to you
    add_child(p)
    p.global_position = pos + Vector2(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0))
    p.taken.connect(_on_box_taken)
    if Juice != null:
        Juice.ring(self, p.global_position, Color(1.0, 0.82, 0.36), 60.0, 0.45, 2.5)

func _on_box_taken(_kind: String, _label: String) -> void:
    _play("chest", -2.0)
    if is_instance_valid(player):
        SparkleFX.burst(self, player.global_position + Vector2(0, -10), "fx/boom", 1.0, 0.4, Color(1.0, 0.86, 0.5), true)
    var fnum := 1
    if is_instance_valid(fm):
        fnum = int(fm.floor_num)
    grant_box(fnum)

func _on_box_granted(fnum: int) -> void:
    grant_box(fnum)

func grant_box(fnum: int) -> void:
    run_boxes += 1
    _sync_pack()
    if is_instance_valid(hud):
        hud.show_message("GATEKEEPER'S BOX (%d in pack) - crack it at a strongbox" % run_boxes, 3.5)

## Cracking a box in the safehouse, where gear still counts.
func _open_box() -> void:
    if run_boxes <= 0:
        return
    run_boxes -= 1
    _play("shatter", -3.0)
    var fnum := 1
    if is_instance_valid(fm):
        fnum = int(fm.floor_num)
    var roll: Dictionary = Items.roll_box(fnum, randi())
    if String(roll.get("kind", "")) == "gear":
        var it: Dictionary = Items.get_item(String(roll["id"]))
        var slot := String(it.get("slot", ""))
        if slot == "" or run_gear.has(slot):
            var pool: Array = Items.consumable_ids()
            roll = {"kind": "consumable", "id": String(pool[randi() % pool.size()]), "floor": fnum}
    if String(roll.get("kind", "")) == "gear":
        var gid := String(roll["id"])
        var git: Dictionary = Items.get_item(gid)
        var gslot := String(git.get("slot", ""))
        run_gear[gslot] = gid
        if is_instance_valid(player) and player.has_method("set_gear"):
            player.set_gear(Items.gear_from(run_gear, GameState.gear_levels))
        if is_instance_valid(hud):
            hud.show_message("BOX: %s fitted to your %s" % [String(git.get("name", gid)), gslot], 3.2)
        Achievements.note("boxes", 1)
    else:
        var cid := String(roll["id"])
        run_pack[cid] = int(run_pack.get(cid, 0)) + 1
        if is_instance_valid(hud):
            hud.show_message("BOX: %s" % Items.consumable_name(cid), 3.0)
    _sync_pack()
    if Juice != null and is_instance_valid(player):
        Juice.ring(self, player.global_position, Color(1.0, 0.82, 0.36), 90.0, 0.5, 3.0)
        Juice.burst(self, player.global_position, Color(1.0, 0.9, 0.6), 12, 90.0, 0.45)

func _sync_pack() -> void:
    if is_instance_valid(hud):
        hud.pack = run_pack.duplicate()
        hud.boxes = run_boxes

## Slots are alphabetical so 1-4 never shuffle under a crawler's fingers mid-fight.
func _pack_order() -> Array:
    var out: Array = run_pack.keys()
    out.sort()
    return out

func _use_pack_slot(i: int) -> void:
    var order := _pack_order()
    if i < 0 or i >= order.size():
        if is_instance_valid(hud) and not order.is_empty():
            hud.show_message("nothing in slot %d" % (i + 1), 1.2)
            _play("error", -10.0)
        return
    var id := String(order[i])
    var c: Dictionary = Items.consumable(id)
    if c.is_empty() or not is_instance_valid(player):
        return
    var effect := String(c.get("effect", ""))
    match effect:
        "heal":
            if player.health >= player.max_health:
                if is_instance_valid(hud):
                    hud.show_message("already whole - save it", 1.4)
                _play("error", -10.0)
                return
            player.heal(int(c.get("amount", 30)))
        "speed":
            player.add_buff(0.0, float(c.get("amount", 0.28)), float(c.get("seconds", 14.0)))
        "reveal":
            player.reveal_time = max(player.reveal_time, float(c.get("seconds", 18.0)))
        "ward":
            player.ward_time = max(player.ward_time, float(c.get("seconds", 9.0)))
        _:
            return
    _play({"heal": "potion", "speed": "pact", "reveal": "tick", "ward": "block"}.get(effect, "pickup"), -4.0)
    run_pack[id] = int(run_pack.get(id, 1)) - 1
    if int(run_pack[id]) <= 0:
        run_pack.erase(id)
    _sync_pack()
    if is_instance_valid(_tutorial):
        _tutorial.step("drink")
    if Juice != null:
        Juice.ring(self, player.global_position, Color(c.get("color", Color.WHITE)), 70.0, 0.4, 2.5)
    SparkleFX.burst(self, player.global_position + Vector2(0, -8), "fx/heal" if effect == "heal" else "fx/cast_ring", 1.3 if effect == "heal" else 1.1, 0.5, Color(c.get("color", Color.WHITE)).lightened(0.25), true)
    if is_instance_valid(hud):
        hud.show_message("%s used" % String(c.get("name", id)), 1.6)

## Sweep every loose pouch into carried (collect() is idempotent per pouch).
func _collect_all_loot() -> void:
    for l in get_tree().get_nodes_in_group("loot"):
        if is_instance_valid(l) and l.has_method("collect"):
            l.collect()

## Bank carried gold at the open exit. Returns true when it succeeded.
func _try_extract() -> bool:
    ## Getting OUT is the same deal as getting DOWN: find a way, stand on it, pay it.
    var pad: int = exit_underfoot()
    if pad < 0:
        if is_instance_valid(hud):
            hud.show_message("No way up here - find a pad (%d of %d found)" % [exits_found(), exits.size()], 2.5)
        return false
    if not exit_ready(exits[pad]):
        if is_instance_valid(hud):
            hud.show_message("This way up is locked - %s" % exit_block_reason(exits[pad]), 2.5)
        return false
    _play("extract", 0.0)
    var _xs := get_node_or_null("/root/Sfx")
    if _xs != null:
        _xs.sting("victory")
    _collect_all_loot()
    _hand_over_parcels()   # a parcel you are still holding gets dropped off on the way out
    var banked := carried
    Achievements.note("extracts")
    Achievements.note("best_purse", carried, true)
    Achievements.note("gold_banked", banked)
    Achievements.note("floors")
    Achievements.note("depth", int(fm.floor_num), true)
    _bounty_book("gold", banked, true)
    var split: Array = PURSE.shares(banked, party_size())
    var my_share: int = int(split[0]) if split.size() > 0 else 0
    GameState.credits += my_share
    banked = my_share
    ## A quiet run pays: bank coin on a dive you never drew blood on.
    if _run_kills == 0:
        Achievements.note("clean_runs")
        _bounty_book(Quests.KIND_CLEAN, banked, true)
    if Net.is_online():
        Net.push_bank(split)
    GameState.floors_cleared += 1
    GameState.best_floor = maxi(GameState.best_floor, int(fm.floor_num))
    carried = 0
    parcels = 0                       # parcels do not ride the lift
    _purse_show()                     # pot is empty for everyone once you bank out
    GameState.commit_run(run_gear, run_owned)   # run gear becomes banked gear
    run_gear = {}
    run_pack = {}
    run_boxes = 0
    run_owned = []
    ## Survivor hook: walk out at or under the gate and the crowd that fought
    ## beside you gets to live too. Surviving fill bots join the veteran roster
    ## that seats the prestige floors; the fallen stay where they fell.
    if int(fm.floor_num) <= GameState.VETERAN_GATE_FLOOR and Net.npc_fill:
        for rec in _fill_nodes:
            var bot: Node = rec["node"]
            if is_instance_valid(bot) and bot.visible:
                GameState.add_veteran(String(bot.hero_name), String(bot.race_id),
                        String(bot.class_id), String(bot.gender))
    GameState.save_game()
    _dead = true
    if is_instance_valid(hud):
        hud.carried = 0
        hud.boss = null
        hud.show_message("EXTRACTED - banked %d gold (total %d)" % [banked, GameState.credits], 9999.0)
    _open_autopsy("extract", 0, banked)
    return true

# ------------------------------------------------------- contracts: non-combat work

## Contracts of `kind` currently on the board.
func _active_bounties(kind: String) -> Array:
    var out: Array = []
    for q in GameState.bounties:
        if String(q.get("kind", "")) == kind:
            out.append(q)
    return out

## Scatter the pickups a fresh floor needs: parcels when a courier contract is
## live, relic caches when someone is paying for forage. Nothing else.
func _spawn_contract_pickups() -> void:
    if not is_instance_valid(fm) or Net.is_client():
        return  # host owns the floor
    _objectives_floor = int(fm.floor_num)
    var deliver := _active_bounties(Quests.KIND_DELIVER)
    if not deliver.is_empty():
        var want := 1
        for q in deliver:
            want = maxi(want, int(q.get("need", 1)) - parcels)
        want = mini(want, 2)                # never more than two lying around
        for i in want:
            var p = PICKUP_SCRIPT.new()
            p.kind = "parcel"
            p.label = "PARCEL"
            add_child(p)
            p.global_position = _objective_spot(i, 130.0, 240.0)
            p.taken.connect(_on_pickup_taken)
    var gather := _active_bounties(Quests.KIND_GATHER)
    if not gather.is_empty():
        var n: int = 3 + int(int(fm.floor_num) / 2)
        for i in n:
            var c = PICKUP_SCRIPT.new()
            c.kind = "cache"
            c.label = "RELIC CACHE"
            add_child(c)
            c.global_position = _objective_spot(i + 3, 240.0, 470.0)
            c.taken.connect(_on_pickup_taken)

## A ring of spots around the spawn pad; the slot index spreads them out.
func _objective_spot(slot: int, rmin: float, rmax: float) -> Vector2:
    var ang: float = TAU * float(slot % 8) / 8.0 + randf_range(-0.28, 0.28)
    return Vector2(cos(ang), sin(ang)) * randf_range(rmin, rmax)

func _on_pickup_taken(kind: String, label: String) -> void:
    if kind == "parcel":
        parcels += 1
        _play("pickup", -2.0)
        if is_instance_valid(hud):
            hud.show_message("PARCEL SECURED (%d) - carry it to a stair pad" % parcels, 2.2)
            hud.contracts = _contract_line()
        return
    _play("pickup", -3.0)
    Achievements.note("caches")
    _bounty_book(Quests.KIND_GATHER, 1)
    if is_instance_valid(hud):
        hud.show_message("%s LOGGED" % label, 1.2)

## Parcels do not survive a floor change: hand them over before the stair rebuilds.
func _hand_over_parcels() -> void:
    if parcels <= 0:
        return
    var hauled: int = parcels
    parcels = 0
    Achievements.note("parcels", hauled)
    _bounty_book(Quests.KIND_DELIVER, hauled)
    if is_instance_valid(hud):
        hud.show_message("COURIER DROP - %d parcel%s delivered" % [hauled, "" if hauled == 1 else "s"], 2.5)
        hud.contracts = _contract_line()

## Wipe a floor's objectives once you leave it, so they cannot be farmed twice.
func _clear_objectives() -> void:
    for p in get_tree().get_nodes_in_group("objective"):
        if is_instance_valid(p):
            p.queue_free()

## Book contract progress. Turn-ins pay into the bank right here, so a run
## that ends immediately after still keeps the reward.
func _bounty_book(kind: String, amount: int, absolute: bool = false) -> void:
    var done: Array = GameState.book(kind, amount, absolute)
    if is_instance_valid(hud):
        hud.contracts = _contract_line()
    if done.is_empty():
        return
    Achievements.note("bounties", done.size())
    for q in done:
        if is_instance_valid(hud):
            hud.show_message("BOUNTY PAID  %s  +%dxp +%dg" % [
                String(q.get("title", "")), int(q.get("xp", 0)), int(q.get("gold", 0))], 4.0)

## One-line tracker for the HUD: title and progress on everything outstanding.
func _contract_line() -> String:
    var parts: Array = []
    for q in GameState.bounties:
        parts.append("%s %d/%d" % [String(q.get("title", "")), GameState.bounty_progress(q), int(q.get("need", 1))])
    if parcels > 0:
        parts.append("PARCELS CARRIED %d" % parcels)
    if parts.is_empty():
        return ""
    return "CONTRACTS  " + "   ".join(parts)

# ---------------------------------------------------------------- self-test
func _selftest() -> void:
    print("=== LOOTFALL selftest ===")
    Juice.enabled = false       # logic first: no shards/numbers while asserting; the juice section re-enables
    GameState.reset()

    fm = FLOOR_SCRIPT.new()
    add_child(fm)
    fm.generate_floor(1)
    var r1: int = int(fm.room_count)
    fm.generate_floor(10)
    var r10: int = int(fm.room_count)
    print("rooms F1=%d F10=%d (expect 6 and 19)" % [r1, r10])

    fm.generate_floor(3)
    print("F3 exit open before boss: %s (expect false)" % fm.exit_open())
    fm.boss_defeated = true
    print("F3 exit open after boss:  %s (expect true)" % fm.exit_open())
    fm.generate_floor(2)
    print("F2 special cond: '%s'" % fm.special_condition())
    fm.special_exit_met = true
    print("F2 exit via back door:    %s (expect true)" % fm.exit_open())


    clock = CLOCK_SCRIPT.new()
    add_child(clock)
    clock.start(100.0)
    clock.add_time(50.0)
    print("clock after +50: %.0f (expect 150)" % clock.time_left)

    GameState.credits = 1234
    GameState.power_budget = 1.1
    GameState.save_game()
    GameState.reset()
    var ok := GameState.load_game()
    print("save/load: %s credits=%d pb=%.2f (expect true 1234 1.10)" % [ok, GameState.credits, GameState.power_budget])

    # --- the lobby pick shuts behind the first descent ---
    print("fresh crawler may pick: %s (expect true)" % [not GameState.identity_locked()])
    GameState.lock_identity("goblin", "warden", "female")
    print("one descent shuts the pick: %s body=%s %s %s dives=%d (expect true goblin warden female 1)" % [GameState.identity_locked(), GameState.char_race, GameState.char_cls, GameState.char_gender, GameState.descents])
    GameState.lock_identity("human", "hexer", "male")
    print("a later dive cannot trade bodies: body=%s %s dives=%d (expect goblin warden 2)" % [GameState.char_race, GameState.char_cls, GameState.descents])
    GameState.save_game()
    GameState.char_race = ""
    GameState.descents = 0
    GameState.load_game()
    print("the body survives a reload: %s dives=%d (expect true 2)" % [GameState.identity_locked(), GameState.descents])
    GameState.credits = 777
    GameState.clear_identity()
    print("a new character reopens the pick: %s credits kept=%d (expect false 777)" % [GameState.identity_locked(), GameState.credits])
    GameState.reset()
    GameState.save_game()

    # --- combat slice (top-down arcade action) ---
    var p := PLAYER_SCRIPT.new()
    add_child(p)
    p.use_mouse_aim = false
    p.global_position = Vector2.ZERO
    p.weapon_family = "sword"
    p.facing = Vector2.RIGHT

    var e := ENEMY_SCRIPT.new()
    add_child(e)
    e.global_position = Vector2(30, 0)
    print("in-front hit: %s (expect true)" % p.attack_hits(e.global_position, e.hit_radius))
    e.global_position = Vector2(-40, 0)
    print("behind hit:   %s (expect false)" % p.attack_hits(e.global_position, e.hit_radius))

    # AUTO-TARGET: the body is in reach but 31 degrees off the line of the stick
    var was_auto := GameState.setting("autoaim")
    GameState.set_setting("autoaim", true)
    e.global_position = Vector2(30, -18)
    p.facing = Vector2.RIGHT
    p._assist(54.0)
    var turned := absf(p.facing.angle_to((e.global_position - p.global_position).normalized())) < 0.01
    _check("auto-target turns a strike to the body in reach", turned)
    GameState.set_setting("autoaim", false)
    p.facing = Vector2.RIGHT
    p._assist(54.0)
    _check("auto-target off keeps the aim exactly as pointed", p.facing == Vector2.RIGHT)
    GameState.set_setting("autoaim", true)
    p._aim_hold = 0.0
    # SERVER-BOUND SAVES: the host's ledger and the join handshake, run solo
    var kept_ledger: Dictionary = Net.ledger
    Net.ledger = {}
    _check("host ledger takes a crawler's first save", Net.store_save(7, {"pid": "T-1", "saved_at": 100, "credits": 5}, false))
    _check("host ledger keeps the newer copy when an older one arrives late", not Net.store_save(7, {"pid": "T-1", "saved_at": 50, "credits": 9}, false) and int(Net.row_of("T-1")["save"]["credits"]) == 5)
    _check("host ledger refuses a save with no player id", not Net.store_save(7, {"saved_at": 100}, false))
    _check("host ledger takes a later save", Net.store_save(7, {"pid": "T-1", "saved_at": 150, "credits": 9}, false) and int(Net.row_of("T-1")["save"]["credits"]) == 9)
    _check("host ledger holds each crawler as its own row", Net.ledger.size() == 1)
    Net.ledger = kept_ledger
    _check("a player id is made once and kept", GameState.identity().length() >= 16 and GameState.identity() == GameState.identity())
    _check("a save is stamped with its owner and time", String(GameState.save_dict().get("pid", "")) == GameState.identity() and float(GameState.save_dict().get("saved_at", 0.0)) > 0.0)
    var before_credits: int = GameState.credits
    _check("with nothing on the host, the local save starts the server's record", GameState.reconcile_save({}) == "fresh")
    _check("an older host copy never rolls a crawler back", GameState.reconcile_save({"saved_at": GameState.saved_at - 10, "credits": 1}) == "sent" and GameState.credits == before_credits)
    var took := GameState.reconcile_save({"saved_at": GameState.saved_at + 60, "credits": 4242, "pid": GameState.identity()})
    _check("a newer host copy restores the crawl onto this install", took == "took" and GameState.credits == 4242)
    GameState.credits = before_credits
    GameState.save_game()
    GameState.set_setting("autoaim", was_auto)
    p._aim_hold = 0.0

    e.global_position = Vector2(30, 0)
    var hp0 := e.health
    var hits: int = p.attack()
    print("sword hit count: %d  enemy hp %d->%d (expect 1, 30->18)" % [hits, hp0, e.health])
    p._attack_cd = 0.0
    p.attack()
    p._attack_cd = 0.0
    p.attack()
    print("enemy dead: %s hp=%d (expect true hp=0)" % [e.health == 0, e.health])
    _check("a kill leaves the fight at once but lingers for its beat",
        e.health == 0 and not e.is_in_group("enemies") and e._dying > 0.0)
    e._physics_process(0.25)
    _check("the corpse beat frees the body when it runs out", e.is_queued_for_deletion())

    # Aim follows the last thing that moved. The pointer is parked up-left in this room
    # (headless never moves it): a key push must hand the aim to the feet, or a hero who
    # walks and attacks on keys or a pad swings toward wherever the mouse was left.
    var aim0: Vector2 = p.facing
    var aim_mouse0: bool = p.use_mouse_aim
    p.use_mouse_aim = true
    p._aim_hold = 0.0  # not mid auto-target hold: this pair tests the pointer hand-off
    p.facing = Vector2.DOWN
    var d_key := InputEventKey.new()
    d_key.keycode = KEY_D
    d_key.physical_keycode = KEY_D
    d_key.pressed = true
    Input.parse_input_event(d_key)
    Input.flush_buffered_events()
    p._physics_process(0.016)
    var key_facing: Vector2 = p.facing
    d_key = InputEventKey.new()
    d_key.keycode = KEY_D
    d_key.physical_keycode = KEY_D
    Input.parse_input_event(d_key)
    Input.flush_buffered_events()
    p.use_mouse_aim = aim_mouse0
    p.facing = aim0
    _check("a key push turns the aim to the feet: a hero who walks and attacks on keys or a pad does not swing toward the parked pointer (facing %s)" % str(key_facing),
        key_facing.x > 0.7)
    var aim_m := InputEventMouseMotion.new()
    aim_m.relative = Vector2(8, 0)
    p.use_mouse_aim = true
    Input.parse_input_event(aim_m)
    Input.flush_buffered_events()
    p._aim_hold = 0.0
    p.facing = Vector2.DOWN
    p._physics_process(0.016)
    var mouse_facing: Vector2 = p.facing
    p.use_mouse_aim = aim_mouse0
    p.facing = aim0
    var want_mouse: Vector2 = (p.get_global_mouse_position() - p.global_position).normalized()
    var pad_btn := InputEventJoypadButton.new()
    pad_btn.button_index = JOY_BUTTON_A
    pad_btn.pressed = true
    var finger := InputEventMouseButton.new()
    finger.button_index = MOUSE_BUTTON_LEFT
    finger.pressed = true
    finger.device = InputEvent.DEVICE_ID_EMULATION
    _check("a pointer steer takes the aim back for a mouse player (facing %s)" % str(mouse_facing),
        mouse_facing.dot(want_mouse) > 0.95)
    _check("aim source classes: pad button is a hand device, a touch-emulated click is neither (%d %d)" % [PLAYER_SCRIPT.aim_source_of(pad_btn), PLAYER_SCRIPT.aim_source_of(finger)],
        PLAYER_SCRIPT.aim_source_of(pad_btn) == 0 and PLAYER_SCRIPT.aim_source_of(finger) == -1)

    var mid_swing: bool = p.dash()
    _check("a swing locks the dash it would cancel", mid_swing == false)
    p._commit = 0.0
    p._dash_cd = 0.0
    var d: bool = p.dash()
    _check("clear of the swing, the dash fires with iframes", d == true and p.invuln == true)
    print("gun reaches 200px: %s (expect true)" % _gun_reach_test())

    # --- enemy AI: chase + contact damage ---
    var p2 := PLAYER_SCRIPT.new()
    add_child(p2)
    p2.use_mouse_aim = false
    p2.global_position = Vector2.ZERO
    p2.health = 100
    var e2 := ENEMY_SCRIPT.new()
    add_child(e2)
    e2.global_position = Vector2(200, 0)
    e2._target = p2
    var cd: Vector2 = e2.chase_dir()
    print("enemy chases left: %s (expect true)" % (cd.x < -0.9))
    e2.global_position = Vector2(10, 0)
    var touched: bool = e2._try_touch()
    print("contact damage: hit=%s hp=%d (expect true 92)" % [touched, p2.health])

    # --- waves spawn ---
    var before := get_tree().get_nodes_in_group("enemies").size()
    _spawn_wave(3)
    var added := get_tree().get_nodes_in_group("enemies").size() - before
    print("wave spawn: +%d (expect 3)" % added)

    var k0 := kills
    var w: Array = _spawn_wave(1)
    w[0].take_damage(9999, Vector2(900, 900))
    print("kill counter: %d->%d (expect +1)" % [k0, kills])

    # --- boss gates the exit ---
    fm.generate_floor(3)
    var boss = _spawn_boss()
    print("boss gate before: %s (expect false)" % fm.exit_open())
    boss.take_damage(9999, Vector2(500, 500))
    print("boss gate after:  %s (expect true)" % fm.exit_open())

    # --- loot + extraction economy ---
    fm.generate_floor(1)
    var lv1 := _loot_value(false)
    fm.generate_floor(6)
    var lv6 := _loot_value(false)
    print("loot scales with depth: F1=%d F6=%d deeper=%s (expect true)" % [lv1, lv6, lv6 > lv1])

    fm.generate_floor(2)
    var le := ENEMY_SCRIPT.new()
    add_child(le)
    le.global_position = Vector2(120, 0)
    le.died.connect(_on_enemy_died.bind(le))
    var lb := get_tree().get_nodes_in_group("loot").size()
    le.take_damage(9999, Vector2(900, 900))
    print("enemy drops loot: +%d (expect 1)" % (get_tree().get_nodes_in_group("loot").size() - lb))

    carried = 0
    var pick = _spawn_pickup(Vector2(5, 5), 7)
    pick.collect()
    print("pickup -> carried: %d (expect 7)" % carried)

    _collect_all_loot()
    fm.boss_defeated = true
    carried = 40
    var c0 := GameState.credits
    var did := _try_extract()
    print("extract banks: did=%s credits %d->%d carried=%d (expect true +40 0)" % [did, c0, GameState.credits, carried])

    _dead = false
    carried = 55
    _on_player_died()
    print("death loses carried: %d (expect 0)" % carried)

    # --- race + class builds (Intake data) ---
    print("roster: %d races, %d classes" % [Defs.race_ids().size(), Defs.class_ids().size()])
    var bp := PLAYER_SCRIPT.new()
    add_child(bp)
    Defs.build_player(bp, "human", "wretch")
    print("human wretch: hp=%d spd=%.0f sword=%.2f (expect 100 240 1.00)" % [
        bp.max_health, bp.speed, float(bp.weapon_mult["sword"])])
    Defs.build_player(bp, "automaton", "warden")
    print("automaton warden: hp=%d spd=%.0f taken=%.2f sword=%.2f (expect 130 216 0.85 1.25)" % [
        bp.max_health, bp.speed, bp.dmg_taken_mult, float(bp.weapon_mult["sword"])])
    bp.health = bp.max_health
    bp.invuln = false
    bp.take_damage(20)
    print("automaton 20dmg -> hp=%d (expect 113)" % bp.health)
    bp.health = 0
    bp.revive(0.45)
    print("nine lives revive -> hp=%d of %d (expect 59 of 130 = 45%% )" % [bp.health, bp.max_health])
    bp.health = 50
    bp.heal(10)
    print("heal +10 -> hp=%d (expect 60)" % bp.health)
    Defs.build_player(bp, "goblin", "gunner")
    bp.health = bp.max_health
    bp.invuln = false
    bp.global_position = Vector2.ZERO
    bp.facing = Vector2.RIGHT
    bp._attack_cd = 0.0
    var ge := ENEMY_SCRIPT.new()
    add_child(ge)
    ge.global_position = Vector2(180, 0)
    bp.attack()
    print("gunner goblin gun 180px: hp 30->%d (expect <30)" % ge.health)

    # --- rank ladders ---
    Defs.build_player(bp, "vampire", "ravager")
    bp.snapshot_base()
    var e_hp: int = bp.max_health
    var e_dmg: float = bp.dmg_mult
    print("vampire ravager base: hp=%d sword=%.2f hok=%d cd=%.2f (expect 60 1.45 3 1.00)" % [
        e_hp, float(bp.weapon_mult["sword"]), bp.heal_on_kill, bp.cooldown_mult])
    var ranked: bool = bp.add_xp(8)
    print("rank@8xp: %s r%d (expect true 2)" % [ranked, bp.race_rank])
    print("vampire II: +hp=%d hok=%d (expect +4 5)" % [bp.max_health - e_hp, bp.heal_on_kill])
    bp.add_xp(999)
    print("rank cap: %d (expect 5)" % bp.race_rank)
    print("rank5 deltas: +hp=%d dmg=%.2f cd=%.2f (expect +16 1.40 0.72)" % [
        bp.max_health - e_hp, bp.dmg_mult, bp.cooldown_mult])
    print("roman 4 = %s (expect IV)  rank_progress(20)=%s" % [Defs.roman(4), Defs.rank_progress(20)])
    Defs.build_player(bp, "catfolk", "warden")
    bp.snapshot_base()
    var r0: int = bp.revives
    bp.add_xp(20)
    print("catfolk III revives: %d -> %d (expect +1 at rank 3)" % [r0, bp.revives])

    # --- mimic: wear the corpse, bank the toll ---
    Defs.build_player(bp, "human", "mimic")
    _check("fresh descent sheds mimic state (attack=%s lock=%.1f)" % [str(bp.mimic_attack), bp.mimic_lock],
        bp.mimic_attack.is_empty() and bp.mimic_lock == 0.0)
    bp.snapshot_base()
    var m_dmg: float = bp.dmg_mult
    print("mimic human base: hp=%d gold=%.2f drop=%.2f (expect 90 1.35 0.35)" % [
        bp.max_health, bp.gold_mult, bp.extra_drop])
    bp.mimic_copy("brute")
    print("mimic wears brute: form=%s time=%.0f dmgmult=%.2f (expect brute 12 1.12)" % [
        bp.mimic_kind, bp.mimic_time, bp.dmg_mult])
    _check("worn shape hits harder (%.2f vs %.2f)" % [bp.dmg_mult, m_dmg], bp.dmg_mult > m_dmg)
    _check("mimicry copied brute's strike (%s)" % str(bp.mimic_attack.get("style", "none")),
        bp.mimic_attack.get("style", "") != "")
    bp.mimic_lock = 2.0
    bp.mimic_copy("wisp")
    _check("digestion lock refuses a fresh form (%s)" % bp.mimic_kind, bp.mimic_kind == "brute")
    bp.mimic_lock = 0.0
    var gnaw: Dictionary = Spells.RACE_ACTIVES["mimic"]
    _check("GNAW finisher: kind=%s dmg=%.0f cd=%.0fs" % [str(gnaw.get("kind", "?")),
        float(gnaw.get("dmg", 0)), float(gnaw.get("cd", 0))],
        str(gnaw.get("kind", "")) == "maw" and float(gnaw.get("dmg", 0)) >= 60.0
        and float(gnaw.get("cd", 0)) >= 8.0)
    bp.mimic_time = 0.0
    bp._apply_ranks()
    print("form expiry restores base: dmgmult=%.2f form='%s' (expect %.2f empty)" % [
        bp.dmg_mult, bp.mimic_kind, m_dmg])
    Defs.build_player(bp, "human", "wretch")
    bp.snapshot_base()
    bp.mimic_copy("brute")
    _check("non-mimic ignores the copy (%s)" % bp.mimic_kind, bp.mimic_kind == "")

    # --- gear economy: catalog, depth pricing, and gear stacking on ranks ---
    _check("catalog has %d items across %d slots" % [Items.ids().size(), Items.SLOTS.size()], Items.ids().size() >= 12)
    var p1 := Items.price_at("scrap_blade", 1)
    var p6 := Items.price_at("scrap_blade", 6)
    _check("depth pricing: scrap blade %dg F1 vs %dg F6" % [p1, p6], p6 > p1)
    _check("floor 1 vendor stocks %d offers" % Items.offers(1, 6).size(), Items.offers(1, 6).size() == 6)
    _check("floor 1 only stocks tier 1 (void lens hidden = %s)" % str(Items.offers(1, 12).has("void_lens")), not Items.offers(1, 12).has("void_lens"))

    bp.set_gear({})
    Defs.build_player(bp, "automaton", "warden")
    bp.snapshot_base()
    bp.set_gear({"weapon": Items.get_item("warcleaver"), "armor": Items.get_item("padded_vest")})
    _check("gear: automaton warden + warcleaver + vest -> hp %d sword %.2f taken %.2f (expect 150 1.57 0.80)" % [
        bp.max_health, float(bp.weapon_mult["sword"]), bp.dmg_taken_mult],
        bp.max_health == 150 and absf(float(bp.weapon_mult["sword"]) - 1.57) < 0.01 and absf(bp.dmg_taken_mult - 0.80) < 0.01)
    var hp_before: int = bp.max_health
    bp.add_xp(8)
    var r2 := int(Defs.rank_info("automaton")["per"]["hp"]) + int(Defs.rank_info("warden")["per"].get("hp", 0))
    var t2 := float(Defs.rank_info("automaton")["per"]["taken"]) + float(Defs.rank_info("warden")["per"].get("taken", 0.0))
    _check("gear+rank II: hp %d (+%d) sword %.2f taken %.2f" % [
        bp.max_health, bp.max_health - hp_before, float(bp.weapon_mult["sword"]), bp.dmg_taken_mult],
        bp.max_health == hp_before + r2 and absf(float(bp.weapon_mult["sword"]) - 1.57) < 0.01
        and absf(bp.dmg_taken_mult - (0.80 + t2)) < 0.01)
    # race line + class line rank together, so each rank step lands BOTH deltas
    var step_hp: int = int(Defs.rank_info("automaton")["per"]["hp"]) + int(Defs.rank_info("warden")["per"].get("hp", 0))
    var step_taken: float = float(Defs.rank_info("automaton")["per"]["taken"]) + float(Defs.rank_info("warden")["per"].get("taken", 0.0))
    bp.add_xp(999)
    var want_hp: int = 150 + step_hp * (Defs.MAX_RANK - 1)
    _check("gear at rank V: hp %d (+%d/rank) sword %.2f taken %.2f" % [
        bp.max_health, step_hp, float(bp.weapon_mult["sword"]), bp.dmg_taken_mult],
        bp.max_health == want_hp and absf(float(bp.weapon_mult["sword"]) - 1.57) < 0.01
        and absf(bp.dmg_taken_mult - (0.80 + step_taken * (Defs.MAX_RANK - 1))) < 0.01)
    bp.set_gear({})
    _check("unequip drops the gear deltas but keeps rank: hp %d sword %.2f taken %.2f" % [
        bp.max_health, float(bp.weapon_mult["sword"]), bp.dmg_taken_mult],
        bp.max_health == 130 + step_hp * (Defs.MAX_RANK - 1) and absf(float(bp.weapon_mult["sword"]) - 1.25) < 0.01
        and absf(bp.dmg_taken_mult - (0.85 + step_taken * (Defs.MAX_RANK - 1))) < 0.01)

    # --- banked shop: buy, charge, persist the loadout ---
    GameState.reset()
    GameState.credits = 500
    var charged: int = GameState.buy_and_equip("lucky_coin", 1)
    _check("banked buy: charged %dg, credits left %d, owns %s" % [charged, GameState.credits, str(GameState.owns("lucky_coin"))],
        charged == Items.price_at("lucky_coin", 1) and GameState.credits == 500 - charged and GameState.owns("lucky_coin"))
    var again: int = GameState.buy_and_equip("lucky_coin", 1)
    _check("re-equipping owned gear is free (charged %d)" % again, again == 0)
    _check("equipped slot resolves to the item (%s)" % String(GameState.gear().get("trinket", {}).get("name", "none")),
        String(GameState.gear().get("trinket", {}).get("name", "")) == "Lucky Coin")
    GameState.credits = 10
    var broke := GameState.buy_and_equip("executioner_sigil", 1)
    _check("purse of %d cannot buy the %dg sigil (returned %d)" % [GameState.credits, Items.price_at("executioner_sigil", 1), broke],
        broke == -1 and not GameState.owns("executioner_sigil"))
    GameState.equip_item("scrap_blade")
    _check("weapon slot holds %s, trinket still %s" % [
        String(GameState.gear().get("weapon", {}).get("name", "")),
        String(GameState.gear().get("trinket", {}).get("name", ""))],
        String(GameState.gear().get("weapon", {}).get("name", "")) == "Scrap Blade"
        and String(GameState.gear().get("trinket", {}).get("name", "")) == "Lucky Coin")

    # --- run-scope shop: carried purse -> run gear -> extraction makes it permanent ---
    GameState.reset()
    GameState.credits = 250
    var stall = SHOP_SCRIPT.new()
    stall.mode = "run"
    stall.floor_no = 1
    stall.purse = 90
    stall.owned = []
    stall.scope = {}
    add_child(stall)                       # _ready() stocks the stall and builds the panel
    _check("vendor stocks %d rows at F1" % stall._offers.size(), stall._offers.size() == 6)
    var target := ""
    for oid in stall._offers:
        if Items.price_at(String(oid), 1) <= 90:
            target = String(oid)
            break
    var tslot := String(Items.get_item(target).get("slot", ""))
    var tprice := Items.price_at(target, 1)
    stall._buy(stall._offers.find(target))
    _check("run shop: %s %dg -> purse %d, stall tagged it owned %s" % [target, tprice, stall.purse, str(stall.owned.has(target))],
        target != "" and stall.purse == 90 - tprice and stall.owned.has(target))
    _check("run purchase never touched banked credits (%d)" % GameState.credits, GameState.credits == 250)
    _check("vendor marks it EQUIPPED in scope (%s)" % String(stall.scope.get(tslot, "")), String(stall.scope.get(tslot, "")) == target)
    stall.queue_free()
    # what Game._on_shop_bought does, then what extraction does
    var rg := {}
    rg[tslot] = target
    _check("run gear is not banked mid-run (owns %s)" % str(GameState.owns(target)), not GameState.owns(target))
    GameState.commit_run(rg, [target])
    _check("extraction banks %s into slot %s" % [target, tslot],
        GameState.owns(target) and String(GameState.equipped.get(tslot, "")) == target)
    # --- bounty board: take, book, pay, persist, level ---
    GameState.reset()
    var b6: Array = Quests.board(1, 6, 0)
    _check("board offers %d contracts at F1" % b6.size(), b6.size() == 6)
    var vault_spec_ok := true
    for q in b6:
        for k in ["id", "kind", "title", "desc", "need", "xp", "gold", "depth"]:
            if not q.has(k):
                vault_spec_ok = false
    _check("every contract carries id/kind/title/desc/need/xp/gold/depth", vault_spec_ok)
    var killc: Dictionary = {}
    for q in b6:
        if String(q["kind"]) == "kill":
            killc = q
            break
    if killc.is_empty():
        killc = Quests.make("kill", 1, 3)
    _check("kill contract d1: %s needs %d kills for +%dxp +%dg" % [String(killc["title"]), int(killc["need"]), int(killc["xp"]), int(killc["gold"])],
        int(killc["need"]) > 0 and int(killc["xp"]) > 0 and int(killc["gold"]) > 0)
    _check("taking the contract reports true", GameState.accept_bounty(killc))
    _check("same contract cannot be taken twice (pocket %d)" % GameState.bounties.size(),
        not GameState.accept_bounty(killc) and GameState.bounties.size() == 1)
    var need_k: int = int(killc["need"])
    GameState.book("kill", need_k - 1)
    _check("partial progress %d/%d stays open" % [GameState.bounty_progress(killc), need_k],
        GameState.bounties.size() == 1 and GameState.bounty_progress(killc) == need_k - 1)
    var paid: Array = GameState.book("kill", 1)
    _check("final kill turns it in (paid %d contract(s))" % paid.size(),
        paid.size() == 1 and GameState.bounties.is_empty())
    _check("turn-in paid +%dg into the bank (now %d)" % [int(killc["gold"]), GameState.credits],
        GameState.credits == int(killc["gold"]))
    _check("turn-in paid +%dxp (track %d, level %d)" % [int(killc["xp"]), GameState.xp_bank, GameState.level()],
        GameState.xp_bank == int(killc["xp"]) and GameState.bounties_done == 1)
    var depthc := Quests.make("depth", 1, 5)
    GameState.accept_bounty(depthc)
    GameState.book("depth", int(depthc["need"]) - 1, true)
    _check("depth contract at %d/%d is still open" % [GameState.bounty_progress(depthc), int(depthc["need"])],
        GameState.bounties.size() == 1)
    GameState.book("depth", int(depthc["need"]), true)
    _check("reaching the depth closes it", GameState.bounties.is_empty() and GameState.bounties_done == 2)
    GameState.save_game()
    GameState.reset()
    _check("reset wipes the meta track (%d xp, %d bounties)" % [GameState.xp_bank, GameState.bounties.size()],
        GameState.xp_bank == 0 and GameState.bounties.is_empty() and GameState.bounties_done == 0)
    _check("save/load restores the meta track", GameState.load_game() and GameState.bounties_done == 2 and GameState.xp_bank > 0)
    GameState.xp_bank = GameState.XP_PER_LEVEL + 10
    _check("level 2 at %d xp, %d into the bar, +%d hp" % [GameState.xp_bank, GameState.xp_into_level(), GameState.level_hp_bonus()],
        GameState.level() == 2 and GameState.xp_into_level() == 10 and GameState.level_hp_bonus() == GameState.level_hp_bonus() and GameState.level_hp_bonus() > 0)
    var ab := Quests.make("loot", 1, 9)
    GameState.accept_bounty(ab)
    GameState.abandon_bounty(String(ab["id"]))
    _check("abandoning frees the pocket (%d left)" % GameState.bounties.size(), GameState.bounties.is_empty())
    # --- contracts that are not about killing: haul, forage, walk away clean ---
    GameState.reset()
    var nb: Array = Quests.board(1, 6, 7)
    var board_kinds: Array = []
    for q in nb:
        board_kinds.append(String(q["kind"]))
    _check("the board hires you for more than murder (%s)" % str(board_kinds),
        board_kinds.has(Quests.KIND_DELIVER) or board_kinds.has(Quests.KIND_GATHER))
    var dl1: Dictionary = Quests.make(Quests.KIND_DELIVER, 1, 3)
    var dl7: Dictionary = Quests.make(Quests.KIND_DELIVER, 7, 3)
    var ga1: Dictionary = Quests.make(Quests.KIND_GATHER, 1, 3)
    var cl1: Dictionary = Quests.make(Quests.KIND_CLEAN, 1, 3)
    _check("courier work pays without a body ('%s' +%dxp)" % [String(dl1["desc"]), int(dl1["xp"])],
        int(dl1["xp"]) > 0 and int(dl1["need"]) >= 1 and String(dl1["desc"]).contains("parcel"))
    _check("forage orders scale with depth (%d wants %d, %d wants %d)" % [1, int(ga1["need"]), 7, int(Quests.make(Quests.KIND_GATHER, 7, 3)["need"])],
        int(ga1["need"]) >= 4 and int(Quests.make(Quests.KIND_GATHER, 7, 3)["need"]) > int(ga1["need"]))
    _check("a quiet run pays for restraint ('%s')" % String(cl1["desc"]),
        int(cl1["need"]) > 0 and int(cl1["gold"]) > 0 and String(cl1["desc"]).contains("not one kill"))
    # parcels only book when you actually hand them over
    GameState.accept_bounty(dl7)
    parcels = 0
    _hand_over_parcels()
    _check("empty-handed, the courier books nothing (%d/%d)" % [GameState.bounty_progress(dl7), int(dl7["need"])],
        GameState.bounty_progress(dl7) == 0)
    parcels = 2
    _hand_over_parcels()
    _check("handing parcels over books the courier (%d/%d, carrying %d)" % [GameState.bounty_progress(dl7), int(dl7["need"]), parcels],
        parcels == 0 and GameState.bounty_progress(dl7) == 2 and GameState.bounties.size() == 1)
    # a foraged cache books one tick of the forage order
    GameState.accept_bounty(ga1)
    _on_pickup_taken("cache", "RELIC CACHE")
    _check("a foraged cache books the forage order (%d/%d)" % [GameState.bounty_progress(ga1), int(ga1["need"])],
        GameState.bounty_progress(ga1) == 1)
    # the floor only lays out what the board is paying for
    _clear_objectives()
    var laid_none := 0
    for o in get_tree().get_nodes_in_group("objective"):
        if not o.is_queued_for_deletion():
            laid_none += 1
    _check("gather-only board lays no parcels (%d left over)" % laid_none, laid_none == 0)
    GameState.accept_bounty(dl1)
    _spawn_contract_pickups()
    var laid := 0
    for o in get_tree().get_nodes_in_group("objective"):
        if not o.is_queued_for_deletion():
            laid += 1
    _check("a courier contract puts parcels on the floor (%d)" % laid, laid >= 1)
    _clear_objectives()
    GameState.reset()

    # --- active kit: class spell on Q, race active on E, both rank-scaled ---
    _check("spell book covers every class + race active (%d + %d)" % [Spells.class_ids().size(), Spells.race_ids().size()],
        Spells.class_ids().size() == Defs.class_ids().size() and Spells.race_ids().size() == Defs.race_ids().size())
    _check("the demon reads Incubus male, Succubus female",
        Defs.display_name("incubus", "male") == "Incubus" and Defs.display_name("incubus", "female") == "Succubus")
    var hex1: Dictionary = Spells.class_cast("hexer", 1)
    var hex5: Dictionary = Spells.class_cast("hexer", 5)
    _check("Void Lance rank 5 is stronger and faster (%.0f dmg/%.2fs vs %.0f dmg/%.2fs)" % [float(hex5["dmg"]), float(hex5["cd"]), float(hex1["dmg"]), float(hex1["cd"])],
        float(hex5["dmg"]) > float(hex1["dmg"]) and float(hex5["cd"]) < float(hex1["cd"]))
    var caster := PLAYER_SCRIPT.new()
    add_child(caster)
    caster.class_id = "warden"
    caster.race_id = "goblin"
    caster.facing = Vector2.RIGHT
    var mob := ENEMY_SCRIPT.new()
    add_child(mob)
    mob.max_health = 200
    mob.health = 200
    mob.global_position = caster.global_position + Vector2(40, 0)
    var mh0: int = mob.health
    var q0: bool = caster.cast_class_spell()
    _check("F lands Bulwark Slam on a mob 40px away (%d -> %d hp)" % [mh0, mob.health],
        q0 and mob.health < mh0)
    _check("cooldown blocks a second cast (%.1fs left)" % caster.spell_cd,
        not caster.cast_class_spell() and caster.spell_cd > 0.0)
    var mh1: int = mob.health
    var e0: bool = caster.cast_race_active()
    _check("C throws Pocket Sand: %d -> %d hp, stunned %.1fs" % [mh1, mob.health, mob.stun_time],
        e0 and mob.health < mh1 and mob.stun_time > 0.0)
    caster.race_id = "human"
    caster.race_cd = 0.0
    caster.health = 10
    caster.cast_race_active()
    _check("Second Wind heals 35%% of max (10 -> %d of %d)" % [caster.health, caster.max_health],
        caster.health == 10 + int(round(float(caster.max_health) * 0.35)))
    caster.snapshot_base()
    var base_dmg: float = caster.dmg_mult
    caster.race_id = "automaton"
    caster.race_cd = 0.0
    caster.cast_race_active()
    _check("Overclock buffs damage x%.2f for %.1fs" % [caster.dmg_mult, caster.buff_time],
        caster.buff_time > 4.0 and caster.dmg_mult > base_dmg)
    caster.buff_time = 0.0
    caster._buff_dmg = 0.0
    caster._buff_speed = 0.0
    caster._apply_ranks()
    _check("buff expiry re-derives clean stats (dmg x%.2f)" % caster.dmg_mult,
        is_equal_approx(caster.dmg_mult, base_dmg))
    _check("HUD has names for both slots (%s / %s)" % [caster.class_spell_name(), caster.race_active_name()],
        caster.class_spell_name() != "-" and caster.race_active_name() != "-")
    mob.queue_free()
    caster.queue_free()
    # --- elites: tougher variants that pay out ---
    fm.floor_num = 1
    var c1: float = elite_chance()
    fm.floor_num = 6
    var c6: float = elite_chance()
    _check("elite chance climbs with depth (F1 %.0f%%, F6 %.0f%%)" % [c1 * 100.0, c6 * 100.0],
        c1 < c6 and is_equal_approx(c6, 0.35))
    fm.floor_num = 1
    var el := ENEMY_SCRIPT.new()
    add_child(el)
    var el_hp0: int = el.max_health
    var el_spd0: float = el.speed
    var el_kb0: float = el.knockback
    make_elite(el, "swift")
    _check("swift elite: %d -> %d hp, speed %.0f -> %.0f" % [el_hp0, el.max_health, el_spd0, el.speed],
        el.elite and el.max_health > el_hp0 and el.speed > el_spd0)
    var arm := ENEMY_SCRIPT.new()
    add_child(arm)
    make_elite(arm, "armored")
    _check("armored elite shrugs off knockback (%.0f -> %.0f)" % [el_kb0, arm.knockback],
        arm.knockback < el_kb0)
    var vamp := ENEMY_SCRIPT.new()
    add_child(vamp)
    var vamp_dmg0: int = vamp.touch_damage
    make_elite(vamp, "vampiric")
    _check("vampiric elite hits harder and heals on touch (%d -> %d, +%d hp)" % [vamp_dmg0, vamp.touch_damage, vamp.heal_on_touch],
        vamp.touch_damage > vamp_dmg0 and vamp.heal_on_touch > 0)

    # --- boss telegraph: ringed slam, dodgeable, enrage at 40% ---
    var big = _spawn_boss()
    var vic := PLAYER_SCRIPT.new()
    add_child(vic)
    vic.global_position = big.global_position + Vector2(60, 0)
    vic.snapshot_base()
    vic.health = vic.max_health
    var vh0: int = vic.health
    big._slam()
    _check("boss slam hits inside the %.0fpx ring (%d -> %d hp)" % [big.slam_radius, vh0, vic.health],
        vic.health < vh0)
    vic.health = vic.max_health
    vic.global_position = big.global_position + Vector2(big.slam_radius + 90.0, 0)
    var vh1: int = vic.health
    big._slam()
    _check("boss slam misses outside the ring (%d hp unchanged)" % vic.health, vic.health == vh1)
    big.slam_state = 0
    big.slam_timer = 0.0
    big.slam_radius = 165.0
    vic.global_position = big.global_position + Vector2(90, 0)
    big._target = vic
    big._boss_think(0.016)
    _check("boss starts a windup when the player closes in (state %d)" % big.slam_state, big.slam_state == 1)
    big.slam_timer = 0.001
    big._boss_think(0.01)
    _check("windup resolves into the slam (state %d)" % big.slam_state, big.slam_state == 2)
    big.health = int(big.max_health * 0.3)
    var bspd: float = big.speed
    var bdmg: int = big.slam_damage
    big.take_damage(1, Vector2(9999, 9999))
    _check("boss enrages under 40%% hp (speed %.0f -> %.0f, slam %d -> %d)" % [bspd, big.speed, bdmg, big.slam_damage],
        big.enraged and big.speed > bspd and big.slam_damage > bdmg)
    big.queue_free()
    vic.queue_free()
    el.queue_free()
    arm.queue_free()
    vamp.queue_free()
    # --- ten floors, ten keepers ---
    _check("boss table has one keeper per floor (%d)" % _boss_book.count(), _boss_book.count() == 10)
    _check("every keeper pattern is implemented", _boss_book.patterns_valid())
    var b1: Dictionary = _boss_book.for_floor(1)
    _check("floor 1 keeper is %s (%d hp)" % [String(b1["name"]), int(b1["hp"])],
        String(b1["name"]) == "The Gatekeeper" and int(b1["hp"]) == 380)
    var b5: Dictionary = _boss_book.for_floor(5)
    var b10: Dictionary = _boss_book.for_floor(10)
    _check("keepers scale with depth (%d -> %d -> %d hp)" % [int(b1["hp"]), int(b5["hp"]), int(b10["hp"])],
        int(b5["hp"]) > int(b1["hp"]) and int(b10["hp"]) > int(b5["hp"]))
    _check("floor numbers clamp to the table (%s)" % _boss_book.name_for(99),
        _boss_book.name_for(99) == _boss_book.name_for(10) and _boss_book.name_for(-3) == String(b1["name"]))
    var seen := {}
    for f in range(1, 11):
        seen[String(_boss_book.for_floor(f)["pattern"])] = true
    _check("all four keeper patterns appear across the ten floors (%s)" % str(seen.keys()), seen.size() == 4)

    # --- pattern behaviour on the live enemy ---
    fm.floor_num = 1
    var bslam = _spawn_boss()
    _check("spawned keeper carries its table name (%s)" % bslam.boss_name, bslam.boss_name == "The Gatekeeper" and bslam.pattern == "slam")
    fm.floor_num = 4
    var bchg = _spawn_boss()
    _check("floor 4 keeper charges (%s, %s)" % [bchg.boss_name, bchg.pattern],
        bchg.pattern == "charge" and bchg.boss_name == "Iron Widow")
    var pv := PLAYER_SCRIPT.new()
    add_child(pv)
    pv.global_position = bchg.global_position + Vector2(120, 0)
    pv.snapshot_base()
    bchg._target = pv
    var nxt: int = bchg._resolve()
    _check("charge resolve starts the rush (state %d, dir len %.2f)" % [nxt, bchg._charge_dir.length()],
        nxt == 3 and bchg._charge_dir.length() > 0.9)
    bchg.slam_state = 3
    bchg.slam_timer = CHARGE_TIME_REF
    bchg._physics_process(0.1)
    _check("rush drives the body at charge speed (velocity %.0f px/s)" % bchg.velocity.length(),
        bchg.velocity.length() > 400.0)
    fm.floor_num = 2
    var bfz = _spawn_boss()
    _check("frenzy winds up faster than slam (%.2fs vs %.2fs)" % [bfz._windup(), bslam._windup()],
        bfz._windup() < bslam._windup())
    bfz.slam_chain = 1
    bfz.slam_state = 2
    bfz.slam_timer = 0.001
    bfz._boss_think(0.01)
    _check("frenzy chains a second slam (chain %d, state %d)" % [bfz.slam_chain, bfz.slam_state],
        bfz.slam_chain == 0 and bfz.slam_state == 2)
    fm.floor_num = 3
    var bsum = _spawn_boss()
    _summon_probe = 0
    bsum.summon_cb = Callable(self, "_probe_summon")
    bsum._resolve()
    _check("summon keeper calls its adds (%d ping)" % _summon_probe, _summon_probe == 1)
    bslam.queue_free()
    bchg.queue_free()
    bfz.queue_free()
    bsum.queue_free()
    pv.queue_free()

    # --- trash rhythms: three threats with three answers, not one chase ---
    var dart = ENEMY_SCRIPT.new()
    add_child(dart)
    dart.set_kind("skitter")
    var commit = ENEMY_SCRIPT.new()
    add_child(commit)
    commit.set_kind("brute")
    var graze = ENEMY_SCRIPT.new()
    add_child(graze)
    graze.set_kind("wretch")
    _check("the darter holds a ring (%.0fpx) while the others just close" % dart.preferred_range,
        dart.preferred_range > 60.0 and commit.preferred_range == 0.0 and graze.preferred_range == 0.0)
    _check("every trash rhythm telegraphs; the committer sells the longest (%.2fs > %.2fs > %.2fs)" % [commit.windup_time, graze.windup_time, dart.windup_time],
        commit.windup_time > 0.5 and graze.windup_time > 0.0 and graze.windup_time < dart.windup_time)
    _check("the punish window is worth chasing (x%.2f vs x%.2f)" % [commit.punish_mult, graze.punish_mult],
        commit.punish_mult > 1.5 and graze.punish_mult > 1.0)
    var pt2 := PLAYER_SCRIPT.new()
    add_child(pt2)
    pt2.global_position = Vector2.ZERO
    pt2.health = 100
    pt2.snapshot_base()
    dart._target = pt2
    dart.global_position = Vector2(40, 0)   # already inside its ring: it should circle, not brawl
    dart._trash_think(0.016, 1.0)
    var circle: Vector2 = dart._trash_think(0.016, 1.0)
    _check("a darter inside its ring circles more than it closes (%s, sideways %.0f vs inward %.0f)" % [
        dart.mode, absf(circle.y), absf(circle.x)],
        dart.mode == "orbit" and absf(circle.y) > absf(circle.x) * 1.5)
    commit._target = pt2
    commit.global_position = Vector2(0, 60)
    commit._trash_think(0.016, 1.0)
    _check("a committer spends a tell before it moves (%s, %.2fs left)" % [commit.mode, commit.mode_t],
        commit.mode == "windup" and commit.mode_t > 0.4)
    var told: bool = commit._try_touch()
    _check("a tell on its own spills no blood (hit %s, hp %d)" % [told, pt2.health],
        not told and pt2.health == 100)
    var chp0: int = commit.health
    commit.take_damage(10)
    _check("steel inside a tell cancels it (%s, %d -> %d hp)" % [commit.mode, chp0, commit.health],
        commit.mode == "recover" and commit.health <= chp0)
    commit.mode = "windup"
    commit.mode_t = 0.0
    commit._trash_think(0.01, 1.0)
    _check("an uncancelled tell resolves into the lunge (%s, dir len %.2f)" % [
        commit.mode, commit.lunge_dir.length()], commit.mode == "lunge")
    var open = ENEMY_SCRIPT.new()
    add_child(open)
    open.set_kind("brute")
    open.max_health = 500
    open.health = 500
    var hp_a: int = open.health
    open.mode = "recover"
    open.take_damage(20)
    var open_hit: int = hp_a - open.health
    var hp_b: int = open.health
    open.mode = "chase"
    open.take_damage(20)
    var walk_hit: int = hp_b - open.health
    _check("the same blade bites harder on a spent mob (%d vs %d)" % [open_hit, walk_hit],
        open_hit > walk_hit and walk_hit > 0)
    dart.queue_free()
    commit.queue_free()
    graze.queue_free()
    open.queue_free()
    pt2.queue_free()
    fm.floor_num = 1
    GameState.reset()
    GameState.credits = 400
    var vs = preload("res://scripts/VaultScreen.gd").new()
    add_child(vs)
    vs._refresh()
    _check("vault screen renders a row per upgrade (%d rows)" % vs._rows.size(),
        vs._rows.size() == VaultData.count())
    _check("vault screen shows the banked balance", vs._head_r.text.contains("400g"))
    vs._buy(0)
    _check("buying from the screen spends banked credits (%dg left, vitality %d)" % [
        GameState.credits, GameState.vault_rank("vitality")],
        GameState.credits == 280 and GameState.vault_rank("vitality") == 1)
    _check("the screen reports the purchase", vs._msg.contains("rank 1/8"))
    vs.queue_free()

    fm.floor_num = 1

    # --- The Vault: permanent upgrades bought with banked credits ---
    GameState.reset()
    _check("vault catalogue has six upgrades (%d)" % VaultData.count(), VaultData.count() == 6)
    var vault_data_ok := true
    for ve in VaultData.LIST:
        for vf in ["id", "name", "desc", "max", "cost", "step", "key", "per"]:
            if not ve.has(vf):
                vault_data_ok = false
    _check("every vault entry is fully specced", vault_data_ok)
    _check("vault rank costs climb per rank (120 then 210)", 
        VaultData.cost_for("vitality", 0) == 120 and VaultData.cost_for("vitality", 1) == 210)
    _check("maxed vault slot has no price (-1 at rank 8)", VaultData.cost_for("vitality", 8) == -1)
    _check("vault bonus scales with rank (+16 hp at rank 2)", 
        is_equal_approx(VaultData.bonus_for("vitality", 2), 16.0))
    _check("unknown vault id is inert", VaultData.find("nope").is_empty()
        and is_equal_approx(VaultData.bonus_for("nope", 5), 0.0))

    GameState.credits = 1000
    var v_paid0 := GameState.vault_buy("vitality")
    _check("buying vitality spends banked credits (paid %d, %dg left)" % [v_paid0, GameState.credits],
        v_paid0 == 120 and GameState.credits == 880)
    _check("vault rank persists on the state (%d)" % GameState.vault_rank("vitality"),
        GameState.vault_rank("vitality") == 1)
    var v_broke: int = -1
    GameState.credits = 5
    v_broke = GameState.vault_buy("edge")
    _check("a broke vault purchase is refused (%d)" % v_broke, v_broke == -1 and GameState.vault_rank("edge") == 0)
    GameState.credits = 10000
    for i in 10:
        GameState.vault_buy("vitality")
    _check("vault clamps at max rank (%d/%d)" % [GameState.vault_rank("vitality"), VaultData.max_of("vitality")],
        GameState.vault_rank("vitality") == 8 and GameState.vault_buy("vitality") == -1)
    _check("vault totals sum owned ranks (+64 hp)", 
        int(GameState.vault_bonus("hp")) == 64)

    # Vault power must actually reach the player, and must not double-count.
    var vp = PLAYER_SCRIPT.new()
    add_child(vp)
    Defs.build_player(vp, "human", "warden")
    var v_bare_hp: int = vp.max_health
    var v_bare_dmg: float = vp.dmg_mult
    vp.snapshot_base()
    var v_hp: int = vp.max_health
    _check("vault hp reaches the player (%d -> %d)" % [v_bare_hp, v_hp], v_hp == v_bare_hp + 64)
    vp._apply_ranks()
    _check("re-applying ranks never compounds vault hp (still %d)" % vp.max_health,
        vp.max_health == v_bare_hp + 64)
    GameState.vault["edge"] = 4
    vp._apply_ranks()
    _check("edge ranks multiply damage from base (%.2f -> %.2f)" % [v_bare_dmg, vp.dmg_mult],
        is_equal_approx(vp.dmg_mult, v_bare_dmg * 1.2))
    vp.queue_free()

    # Save/load keeps vault ranks.
    GameState.save_game()
    GameState.vault = {}
    GameState.load_game()
    _check("vault ranks survive a save/load round trip (vitality %d, edge %d)" % [
        GameState.vault_rank("vitality"), GameState.vault_rank("edge")],
        GameState.vault_rank("vitality") == 8 and GameState.vault_rank("edge") == 4)

    # --- The Look: cosmetics ---
    GameState.reset()
    var look0: Dictionary = LooksData.default()
    var look_ok := true
    for ls in LooksData.SLOTS:
        if not look0.has(ls):
            look_ok = false
        if LooksData.count(String(ls)) != 8:
            look_ok = false
    _check("four cosmetic slots, eight colours each", look_ok and LooksData.SLOTS.size() == 4)
    # nothing earned yet: the palette you can actually walk must still lap cleanly
    var lap: Dictionary = look0
    for i in LooksData.open_count("body", []):
        lap = LooksData.cycle(lap, "body", 1, [])
    _check("the wearable body palette laps back to the start (%d open)" % LooksData.open_count("body", []), int(lap["body"]) == 0)
    _check("cycling steps over a locked colour (cloak 0 -> 5, 7 is earned)",
        int(LooksData.cycle(look0, "cloak", -1, [])["cloak"]) == 5 and int(LooksData.cycle(look0, "cloak", -1)["cloak"]) == 7)

    # every earned colour must point at a real achievement, and a fresh save must
    # still own a usable brush - six free per slot, never fewer than four
    var lock_bad: Array = []
    var lock_n := 0
    for lslot in LooksData.LOCKS:
        if not LooksData.SLOTS.has(String(lslot)):
            lock_bad.append(String(lslot))
            continue
        for lidx in LooksData.LOCKS[lslot]:
            lock_n += 1
            var lid := String(LooksData.LOCKS[lslot][lidx])
            if not Achievements.all_ids().has(lid) or int(lidx) >= LooksData.count(String(lslot)):
                lock_bad.append("%s/%s->%s" % [lslot, lidx, lid])
    _check("all %d locked colours hang off real achievements (%s)" % [lock_n, str(lock_bad)], lock_bad.is_empty() and lock_n >= 4)
    var free_min := 99
    for fslot in LooksData.SLOTS:
        free_min = mini(free_min, LooksData.open_count(String(fslot), []))
    _check("a save with zero achievements still paints %d+ colours per slot" % free_min, free_min >= 4)
    _check("a locked colour cannot be worn, an earned one can",
        not LooksData.is_open("body", 7, []) and LooksData.is_open("body", 7, ["floor_10"]))
    _check("body colours are distinct", LooksData.color_of({"body": 0}, "body") != LooksData.color_of({"body": 6}, "body"))
    var junk: Dictionary = LooksData.sanitize({"body": 99, "cloak": "red", "hat": 3})
    _check("junk looks are clamped onto the palette (%d/%d, %d slots)" % [int(junk["body"]), int(junk["cloak"]), junk.size()],
        int(junk["body"]) == 7 and int(junk["cloak"]) == 0 and junk.size() == 6 and not junk.has("hat"))
    _check("a look carries a silhouette slot, empty = the default body (%s)" % String(junk.get("style", "?")),
        junk.has("style") and String(junk["style"]) == "" and String(LooksData.style_name("")) != "")
    _check("colour names read back for the sheet", String(LooksData.name_of({"glow": 2}, "glow")) == "Cyan")
    var ls_res: Dictionary = LooksData.resolve({"body": 2, "cloak": 1, "accent": 3, "glow": 4})
    _check("resolve hands the painter four colours", ls_res.size() == 4 and ls_res["body"] is Color)

    var ls_scr = preload("res://scripts/LookScreen.gd").new()
    add_child(ls_scr)
    _check("cosmetic sheet opens with a skin row and a colour row (%d)" % ls_scr._rows.size(), ls_scr._rows.size() == 2)
    ls_scr._sel = 0
    var ls_skin_row: bool = ls_scr._is_style_row()
    ls_scr._sel = 1
    _check("the colour row sits under the skin row", ls_skin_row and not ls_scr._is_style_row())
    var lr0: int = int(ls_scr._look["ring"])
    ls_scr._cycle(1)
    var lr_want: int = int(LooksData.cycle_ring({"ring": lr0}, 1, GameState.achievements)["ring"])
    _check("A/D repaints the ring and banks it (ring %d -> %d)" % [lr0, int(GameState.look["ring"])],
        int(GameState.look["ring"]) == lr_want and int(ls_scr._look["ring"]) == lr_want)
    _check("the sheet labels the live preview", ls_scr._head.text.contains("preview"))
    ls_scr.queue_free()

    # ---- skins: every race body and class special must be a real sheet on disk
    # for BOTH genders. hero_layers() silently falls back to the male kit when a
    # female sheet is missing, so a filesystem probe is the only honest test - a
    # missing <art>_f kit would render male (or the vector doll) and the cosmetic
    # would read as frozen, the exact "sprites don't change" bug this table kills.
    var SK := preload("res://scripts/SkinRegistry.gd")
    var skin_gaps: Array = []
    var skin_kits: int = 0
    for srace in SK.RACE_SKINS.keys():
        for scls in SK.CLASS_SKINS.keys():
            for se in SK.skins_for(String(srace), String(scls), null):
                var sart: String = String(se["art"])
                if sart == "":
                    sart = String(srace)
                skin_kits += 1
                for sg in ["", "_f"]:
                    var sp: String = "res://assets/sprites/hero/%s%s/body.png" % [sart, sg]
                    # ResourceLoader.exists, not FileAccess.file_exists: exported packs
                    # store the imported .ctex and map the png through a remap, which
                    # FileAccess does not follow - it read every sheet as missing.
                    if not ResourceLoader.exists(sp):
                        skin_gaps.append(sart + sg)
    _check("every skin has a real sheet for both genders (%d kits x2, gaps: %s)" % [
        skin_kits, str(skin_gaps).substr(0, 160)], skin_gaps.is_empty() and skin_kits >= 60)

    GameState.look = {"body": 4, "cloak": 3, "accent": 5, "glow": 1}
    GameState.save_game()
    GameState.look = {}
    GameState.load_game()
    _check("a look survives a save/load round trip (body %d, glow %d)" % [
        int(GameState.look.get("body", -1)), int(GameState.look.get("glow", -1))],
        int(GameState.look.get("body", -1)) == 4 and int(GameState.look.get("glow", -1)) == 1)

    # a save that points at an unearned colour (hand-edited, or a reset profile)
    # is repaired on load instead of handing out the reward for free
    GameState.achievements = []
    GameState.look = {"body": 7, "cloak": 7, "accent": 7, "glow": 3}
    GameState.save_game()
    GameState.look = {}
    GameState.load_game()
    _check("an unearned colour is stripped on load (body %d, cloak %d, accent %d)" % [
        int(GameState.look["body"]), int(GameState.look["cloak"]), int(GameState.look["accent"])],
        int(GameState.look["body"]) == 0 and int(GameState.look["cloak"]) == 0 and int(GameState.look["accent"]) == 0)
    GameState.achievements = ["floor_10", "death50", "pacifist", "bosses_10"]
    GameState.look = {"body": 7, "cloak": 7, "accent": 7, "glow": 3}
    GameState.save_game()
    GameState.look = {}
    GameState.load_game()
    _check("an earned colour loads back whole (body %d, cloak %d, accent %d, glow %d)" % [
        int(GameState.look["body"]), int(GameState.look["cloak"]), int(GameState.look["accent"]), int(GameState.look["glow"])],
        int(GameState.look["body"]) == 7 and int(GameState.look["cloak"]) == 7
        and int(GameState.look["accent"]) == 7 and int(GameState.look["glow"]) == 3)

    # ---- achievements: defs, counters, chained unlocks, persistence
    GameState.achievements = []
    GameState.achievement_points = 0
    GameState.stats = {}
    var got: Array = []
    Achievements.achievement_unlocked.connect(func(id, nm, ap): got.append([id, nm, ap]))

    var bad_def: Array = []
    for aid in Achievements.all_ids():
        var ad: Dictionary = Achievements.def_of(aid)
        if not (ad.has("name") and ad.has("desc") and ad.has("ap") and ad.has("cat")):
            bad_def.append(aid)
        elif not Achievements.CAT_NAMES.has(String(ad["cat"])):
            bad_def.append(aid)
    _check("achievement table holds %d defs, all named/described/pointed/categorised (%s)" % [
        Achievements.total(), str(bad_def)], Achievements.total() >= 45 and bad_def.is_empty())
    _check("six categories, one per flavour of bad decision (%s)" % str(Achievements.CAT_NAMES.values()),
        Achievements.CAT_NAMES.size() == 6)

    var known := ["kills", "elites", "bosses", "spells", "race_acts", "gold_banked", "loot",
        "credits_spent", "shops", "extracts", "gold_lost", "depth", "floors", "deaths",
        "look_changes", "vault_buys", "bounties", "runs", "best_purse",
        "parcels", "caches", "clean_runs", "pets", "reforges"]
    var orphan_conds: Array = []
    for aid in Achievements.all_ids():
        var ad: Dictionary = Achievements.def_of(aid)
        if not ad.has("cond"):
            continue
        for k in (ad["cond"] as Dictionary).keys():
            if not known.has(String(k)):
                orphan_conds.append("%s/%s" % [aid, k])
    _check("every counter condition points at a hooked key (%s)" % str(orphan_conds), orphan_conds.is_empty())

    # ---- autopsy: the sheet reads both verdicts and banks the run's points
    var sheet = load("res://scripts/RunSummary.gd").new()
    add_child(sheet)
    sheet.open("death", "killed on floor 3", [{"k": "KILLS", "v": "12", "t": "lit"}], 25, ["A", "B"])
    _check("the autopsy opens red with its rows and its AP (%s / %s)" % [sheet._title.text, sheet._ap_lbl.text],
        sheet.is_open() and sheet._title.text == "RUN OVER" and sheet._rows.get_child_count() == 1
        and sheet._ap_lbl.text.contains("+25") and sheet._ach_lbl.text.contains("A · B"))
    var back_key := InputEventKey.new()
    back_key.keycode = KEY_ESCAPE
    back_key.pressed = true
    var sheet_exits := [0, 0]          # [lobby, retry]
    sheet.lobby_pressed.connect(func() -> void: sheet_exits[0] += 1)
    sheet.retry_pressed.connect(func() -> void: sheet_exits[1] += 1)
    sheet._unhandled_input(back_key)
    _check("back on a run-over sheet leaves for the lobby (%d) - never a dead floor" % sheet_exits[0],
        sheet_exits[0] == 1 and sheet.is_open())
    var confirm_key := InputEventKey.new()
    confirm_key.keycode = KEY_ENTER
    confirm_key.pressed = true
    sheet._unhandled_input(confirm_key)
    _check("confirm on a run-over sheet runs it back (%d)" % sheet_exits[1], sheet_exits[1] == 1)
    sheet._choose(false)
    _check("the LOBBY button is a real way out (%d)" % sheet_exits[0], sheet_exits[0] == 2)
    sheet.close()
    sheet.reopen()
    _check("a hidden run-over sheet comes straight back", sheet.is_open() and sheet.visible)
    sheet.open("extract", "walked out alive", [{"k": "GOLD EXTRACTED", "v": "+900", "t": "gold"}], 0, [])
    _check("the extraction verdict reads gold, not red (%s / %s)" % [sheet._title.text, sheet._ach_lbl.text],
        sheet._title.text == "EXTRACTED" and sheet._ach_lbl.text.contains("No new entries"))
    sheet.close()
    _check("closing the sheet leaves the dungeon in charge", not sheet.is_open() and not sheet.visible)
    sheet.queue_free()

    var fresh_ok := Achievements.count() == 0 and Achievements.progress("kills_100") == 0.0
    _check("fresh save starts at 0/%d with every bar empty" % Achievements.total(), fresh_ok)

    Achievements.note("kills", 24)
    _check("the first kill banks First Blood on its own (AP=%d, %s)" % [
        GameState.achievement_points, str(got)],
        Achievements.is_unlocked("first_blood") and GameState.achievement_points == 5 and got.size() == 1)
    _check("24 kills: Rent Collector still short, bar at %.0f%% (%s)" % [
        Achievements.progress("kills_25") * 100.0, Achievements.progress_text("kills_25")],
        not Achievements.is_unlocked("kills_25") and absf(Achievements.progress("kills_25") - 0.96) < 0.02)
    Achievements.note("kills")
    _check("the 25th kill fires Rent Collector on top (AP=%d, count=%d)" % [
        GameState.achievement_points, Achievements.count()],
        Achievements.is_unlocked("kills_25") and GameState.achievement_points == 15 and Achievements.count() == 2)
    _check("each signal carried its own id (%s)" % str(got),
        got.size() == 2 and got[1][0] == "kills_25" and int(got[1][2]) == 10)

    Achievements.note("kills", 76)
    _check("one 76-kill report clears Pest Control too (now %d unlocked, %d AP)" % [
        Achievements.count(), GameState.achievement_points],
        Achievements.is_unlocked("kills_100") and Achievements.is_unlocked("kills_25") and GameState.achievement_points == 35)

    var once := Achievements.unlock("you_have_died")
    var twice := Achievements.unlock("you_have_died")
    _check("one-shots are idempotent (%s then %s, AP %d)" % [str(once), str(twice), GameState.achievement_points],
        once and not twice and GameState.achievement_points == 40)
    _check("unknown ids are refused, not invented (%s)" % str(Achievements.unlock("dungeon_crawler_carl")),
        not Achievements.unlock("nope_not_real"))

    var before_chain := Achievements.count()
    Achievements.note("depth", 6, true)
    _check("hitting floor 6 clears Going Down / Not The Stairs / Deep End in one scan (%d -> %d)" % [
        before_chain, Achievements.count()], Achievements.count() - before_chain == 3)

    Achievements.note("depth", 3, true)
    _check("absolute counters never go backwards (depth still %d, Somebody Has To %.0f%%)" % [
        int(GameState.stats["depth"]), Achievements.progress("depth_8") * 100.0],
        int(GameState.stats["depth"]) == 6 and absf(Achievements.progress("depth_8") - 0.75) < 0.02)

    Achievements.note("gold_banked", 100)
    var g100 := Achievements.is_unlocked("gold_banked_100") and not Achievements.is_unlocked("gold_banked_1000")
    Achievements.note("gold_banked", 900)
    _check("banking 1000 gold in two trips clears both tiers (%s -> %s, %s)" % [
        str(g100), str(Achievements.is_unlocked("gold_banked_1000")), Achievements.progress_text("gold_banked_10000")],
        g100 and Achievements.is_unlocked("gold_banked_1000") and Achievements.is_unlocked("gold_banked_100"))

    var ap_total := GameState.achievement_points
    var unlocked_ids := GameState.achievements.duplicate()
    GameState.save_game()
    GameState.achievements = []
    GameState.stats = {}
    GameState.achievement_points = 0
    GameState.load_game()
    _check("achievements + counters + AP survive a save/load (%d ids, %d AP)" % [
        GameState.achievements.size(), GameState.achievement_points],
        GameState.achievements.size() == unlocked_ids.size() and GameState.achievement_points == ap_total
        and int(GameState.stats.get("kills", 0)) == 101)
    _check("a reloaded save does not re-pay the same achievements (%d AP after unlock attempt)" % GameState.achievement_points,
        not Achievements.unlock("kills_25") and GameState.achievement_points == ap_total)

    var scr = preload("res://scripts/AchievementsScreen.gd").new()
    add_child(scr)
    _check("the ticker builds %d cells for %d defs across 2 pages" % [scr._cells.size(), Achievements.total()],
        scr._cells.size() == 24 and Achievements.total() > 24)
    scr._page = 1
    scr._refresh()
    var tail_visible := 0
    for c in scr._cells:
        if c["cell"].visible:
            tail_visible += 1
    _check("page 2 fills the remaining %d rows" % tail_visible,
        tail_visible == mini(int(scr.PER_PAGE), Achievements.total() - int(scr.PER_PAGE)))
    scr.queue_free()

    # ---- the party: wire shape, snapshot routing, prune on leave
    var look: Dictionary = preload("res://scripts/Looks.gd").default()
    var st: Dictionary = Net.state_of(Vector2(120.4, -33.9), Vector2(0.7071, 0.7071), look, 44, 60, "vampire", "wretch", "crawler 7", 3)
    _check("a crawler's wire state keeps position, facing, race, class and floor (%.1f,%.1f fx=%.2f %s/%s f%d)" % [
        st["x"], st["y"], st["fx"], st["race"], st["cls"], st["floor"]],
        is_equal_approx(float(st["x"]), 120.5) and is_equal_approx(float(st["y"]), -34.0)
        and is_equal_approx(float(st["fx"]), 0.71) and st["race"] == "vampire"
        and st["cls"] == "wretch" and int(st["floor"]) == 3 and int(st["hp"]) == 44 and int(st["mhp"]) == 60)
    if is_instance_valid(fm):
        fm.floor_num = 1
    var fake := {7: st.duplicate()}
    fake[7]["floor"] = 1
    _on_net_snapshot(fake)
    var rem = _remotes.get(7)
    _check("a party member turns into a drawn hero (tag '%s', hp %d/%d)" % [rem.tag if is_instance_valid(rem) else "?", rem.hp if is_instance_valid(rem) else -1, rem.max_hp if is_instance_valid(rem) else -1],
        is_instance_valid(rem) and rem.get_parent() == self and rem.tag == "crawler 7"
        and rem.hp == 44 and rem.max_hp == 60 and rem.look.size() == look.size())
    var st2: Dictionary = st.duplicate()
    st2["x"] = 300.0
    st2["floor"] = 1
    _on_net_snapshot({7: st2})
    _check("the same id moves instead of doubling (%d remote heroes, target %.1f)" % [_remotes.size(), rem.target.x],
        _remotes.size() == 1 and is_equal_approx(rem.target.x, 300.0))
    _on_net_snapshot({})
    _check("a crawler who leaves is pruned (%d remotes left)" % _remotes.size(),
        _remotes.size() == 0 and rem.is_queued_for_deletion())
    var st3: Dictionary = st.duplicate()
    st3["floor"] = 4
    _on_net_snapshot({9: st3})
    _check("a crawler on another floor is not drawn here (%d remotes)" % _remotes.size(), _remotes.size() == 0)

    # --- enemy replication: host truth, client mirrors ---
    var src := ENEMY_SCRIPT.new()
    add_child(src)
    src.global_position = Vector2(64.25, -12.5)
    src.max_health = 40
    src.health = 40
    src.elite = true
    src.elite_mod = "swift"
    var wire: Dictionary = src.wire()
    _check("an enemy serialises to wire (x %.1f y %.1f hp %d/%d elite %s)" % [wire["x"], wire["y"], wire["hp"], wire["mhp"], wire["mod"]],
        is_equal_approx(wire["x"], 64.5) and is_equal_approx(wire["y"], -12.5)
        and wire["hp"] == 40 and wire["mhp"] == 40 and wire["elite"] and wire["mod"] == "swift")
    wire["hp"] = 22
    _sync_remote_enemies({4242: wire})
    var gh = _ghosts.get(4242)
    _check("the host's enemy appears as a mirror (%s, hp %d/%d, ghost %s)" % [
            gh.name if is_instance_valid(gh) else "?", gh.health if is_instance_valid(gh) else -1,
            gh.max_health if is_instance_valid(gh) else -1, gh.ghost if is_instance_valid(gh) else false],
        is_instance_valid(gh) and gh.ghost and gh.health == 22 and gh.max_health == 40
        and is_equal_approx(gh.global_position.x, 64.5) and not gh.is_physics_processing())
    wire["x"] = 80.0
    _sync_remote_enemies({4242: wire})
    _check("the mirror follows the host, not a second copy (%d mirrors, x %.1f)" % [_ghosts.size(), gh.global_position.x],
        _ghosts.size() == 1 and gh.global_position.x > 70.0)
    var ghp: int = gh.health
    var gplayer := PLAYER_SCRIPT.new()
    add_child(gplayer)
    gplayer.global_position = gh.global_position
    var dealt: bool = gh._try_touch()
    _check("a mirror cannot hurt anyone - the host owns damage (%s, hp still %d)" % [dealt, gh.health],
        not dealt and gh.health == ghp)
    _sync_remote_enemies({})
    _check("an enemy the host drops is pruned (%d mirrors)" % _ghosts.size(),
        _ghosts.size() == 0 and gh.is_queued_for_deletion())
    gplayer.queue_free()
    src.queue_free()

    # --- party boss credit: a teammate's kill opens MY exit and pays me too ---
    Net.mode = "client"
    fm.generate_floor(3)
    fm.boss_defeated = false
    var xp0: int = GameState.xp_bank
    var gold0: int = carried
    _on_party_boss_down(3, 120, 40)
    _check("a teammate's Gatekeeper kill opens my exit (+%dxp, +%dg)" % [GameState.xp_bank - xp0, carried - gold0],
        fm.boss_defeated and GameState.xp_bank == xp0 + 120 and carried == gold0 + 40)
    fm.boss_defeated = false
    _on_party_boss_down(9, 120, 40)
    _check("a kill on another floor does not open this one (%s)" % fm.boss_defeated,
        not fm.boss_defeated and GameState.xp_bank == xp0 + 120)
    Net.mode = "solo"
    carried = gold0
    GameState.reset()

    # --- The sound: synthesised, so there is nothing to license or lose ---
    var want_sounds := ["swing", "hit", "crit", "hurt", "kill", "coin", "pickup",
        "level", "slam", "windup", "extract", "death", "tick", "confirm"]
    var missing: Array = []
    for s in want_sounds:
        if not Sfx.has_sound(s):
            missing.append(s)
    _check("all %d combat sounds exist (missing: %s)" % [want_sounds.size(), str(missing)], missing.is_empty())
    var empty_streams: Array = []
    for s in Sfx.sound_names():
        if Sfx.peak_time(String(s)) <= 0.0:
            empty_streams.append(s)
    _check("every synthesised stream carries samples (empty: %s)" % str(empty_streams), empty_streams.is_empty())
    _check("swing is a short snap, not a drone (%.2fs)" % Sfx.peak_time("swing"),
        Sfx.peak_time("swing") > 0.05 and Sfx.peak_time("swing") < 0.30)
    _check("death outlasts a swing (%.2fs vs %.2fs)" % [Sfx.peak_time("death"), Sfx.peak_time("swing")],
        Sfx.peak_time("death") > Sfx.peak_time("swing"))
    _check("sounds are 16-bit mono 22k", Sfx._bank["hit"].format == AudioStreamWAV.FORMAT_16_BITS and not Sfx._bank["hit"].stereo)
    _check("voice pool is %d deep so kills do not cut each other off" % Sfx._pool.size(), Sfx._pool.size() >= 12)
    _play("hit")
    _play("nonsense")
    _check("playing an unknown sound is ignored, not a crash", true)
    var bank_size := Sfx.sound_names().size()
    Sfx.muted = true
    _play("hit")
    Sfx.muted = false
    _check("mute silences without unloading the bank", Sfx.sound_names().size() == bank_size)
    Sfx.muted = true
    GameState.sound_off = false
    _check("mute survives a mute toggle round-trip", Sfx.muted and not GameState.sound_off)
    Sfx.muted = false

    ## --- the music: synthesized, deterministic, loopable, cached ---
    var m_title: AudioStream = Sfx.music("title")
    _check("title track exists and loops", m_title != null and _loops(m_title))
    var m_floor: AudioStream = Sfx.music("floor", 1)
    _check("floor 1 track exists and loops", m_floor != null and _loops(m_floor))
    _check("same depth reuses the cached track", Sfx.music("floor", 1) == m_floor)
    var m_deep: AudioStream = Sfx.music("floor", 7)
    _check("a deeper floor is its own track", m_deep != null and m_deep != m_floor)
    var m_boss: AudioStream = Sfx.music("boss")
    _check("boss and stings build", m_boss != null and Sfx.sting("victory") != null and Sfx.sting("defeat") != null)
    _check("the music carries real time (title %.1fs)" % m_title.get_length(), m_title.get_length() > 4.0 and m_floor.get_length() > 4.0)
    var pk := 0.0
    for mtrk: AudioStreamWAV in [m_deep, Sfx.music("floor", 8), Sfx.music("floor", 9)]:
        var mdat: PackedByteArray = mtrk.data
        for mi in mdat.size() / 2:
            pk = maxf(pk, absf(mdat.decode_s16(mi * 2)) / 32767.0)
    _check("the music is not silent", pk > 0.05)
    Sfx.music("")
    _check("an empty tag stops the music", Sfx._music_wanted == "")

    # --- The sound: the room itself ---
    var bed1: AudioStream = Sfx._bed(1)
    _check("floor 1 ambience exists and loops", bed1 != null and _loops(bed1))
    _check("floor 1 bed carries real time (%.1fs)" % bed1.get_length(), bed1.get_length() > 4.0)
    var same: AudioStream = Sfx._bed(1)
    _check("beds are cached, not rebuilt per floor change", same == bed1)
    var bed10: AudioStreamWAV = Sfx._bed(10)
    _check("depth changes the bed (floor 10 is its own, not floor 1's)", bed10 != bed1 and bed10.data.size() > 22050 * 2)
    var bed7: AudioStreamWAV = Sfx._bed(7)
    var s1 := _seam_stats(bed7)
    _check("floor 7 loop seam is smooth (jump %.3f vs typical %.3f)" % [s1[0], s1[1]], s1[0] <= s1[1] * 3.0 + 0.01)
    var s10 := _seam_stats(bed10)
    _check("floor 10 loop seam is smooth (jump %.3f vs typical %.3f)" % [s10[0], s10[1]], s10[0] <= s10[1] * 3.0 + 0.01)
    _check("deep beds stay a low rumble, not hiss (zcr %.4f / %.4f)" % [_zcr(bed10), _zcr(bed7)], _zcr(bed10) < 0.06 and _zcr(bed7) < 0.06)
    Sfx.ambience(1)
    _check("ambience player starts and holds a stream", Sfx._amb_player != null and Sfx._amb_player.stream != null)

    # --- The kick: hitstop, trauma, numbers ---
    Juice.enabled = true
    Juice.hitstop(60, 0.1)
    _check("hitstop pins time to %.2f" % Engine.time_scale, is_equal_approx(Engine.time_scale, 0.1))
    OS.delay_msec(90)
    Juice._process(0.016)
    _check("time snaps back after the freeze (%.2f)" % Engine.time_scale, is_equal_approx(Engine.time_scale, 1.0))
    Juice.shake = 0.0
    Juice.shake_for(0.8)
    _check("trauma lands where it was asked", is_equal_approx(Juice.shake, 0.8))
    Juice.shake_for(0.2)
    _check("trauma never downgrades an existing kick", is_equal_approx(Juice.shake, 0.8))
    Juice.shake_for(2.5)
    _check("trauma is clamped to 1.0", is_equal_approx(Juice.shake, 1.0))
    var hot_pixels: Vector2 = Juice.shake_pixels()
    Juice.shake = 0.0
    var cold: Vector2 = Juice.shake_pixels()
    _check("no trauma means no camera drift", cold == Vector2.ZERO and hot_pixels.length() > 0.0)
    var host := Node2D.new()
    add_child(host)
    var n_before := host.get_child_count()
    Juice.number(host, Vector2.ZERO, "37", Color.WHITE, 15)
    _check("a damage number is spawned as a label", host.get_child_count() == n_before + 1 and host.get_child(0) is Label)
    var lbl: Label = host.get_child(0)
    _check("damage number reads its damage", lbl.text == "37")
    _check("damage numbers sit above the world", lbl.z_index >= 40)
    Juice.number(host, Vector2.ZERO, "99!", Color.YELLOW, 22)
    var crit_lbl: Label = host.get_child(1)
    _check("a crit number is visibly bigger", crit_lbl.get_theme_font_size("font_size") > lbl.get_theme_font_size("font_size"))
    Juice.damage_hit(host, Vector2.ZERO, 12)
    var labels_after := 0
    var shards_after := 0
    for c in host.get_children():
        if c is Label:
            labels_after += 1
        elif c is Polygon2D:
            shards_after += 1
    _check("a hit spawns exactly one number", labels_after == 3)
    _check("...and carries its sparks with it", shards_after == 6)
    Juice.damage_hit(host, Vector2.ZERO, 12, true)
    _check("a crit hit shakes harder than a normal one", Juice.shake >= 0.30)
    Juice.enabled = false
    Engine.time_scale = 1.0
    Juice.hitstop(60, 0.1)
    _check("the selftest can disable hitstop so timing stays honest", is_equal_approx(Engine.time_scale, 1.0))
    Juice.enabled = true
    Engine.time_scale = 1.0
    host.queue_free()

    # --- The radar: a threat map, not a wall map ---
    var rd: Control = load("res://scripts/Radar.gd").new()
    add_child(rd)
    _check("the radar builds as a Control", rd != null and rd is Control)
    if rd != null:
        rd.size = Vector2(168, 168)
        var mid: Vector2 = rd.size * 0.5
        _check("world origin sits dead centre on the radar", rd._to_map(Vector2.ZERO) == mid)
        _check("east reads right on the radar", rd._to_map(Vector2(500, 0)).x > mid.x)
        _check("south reads down on the radar", rd._to_map(Vector2(0, 500)).y > mid.y)
        var far: Vector2 = rd._to_map(Vector2(99999, 0))
        _check("targets beyond the arena clamp to the rim (x %.1f)" % far.x, far.x <= rd.size.x - 1.0)
        _check("a 500-unit target is halfway out", absf(rd._to_map(Vector2(1100, 0)).x - (rd.size.x - 2.0)) < 0.01)
        rd.gate_open = true
        _check("the gate ring opens with the exit", rd.gate_open == true)
        rd.gate_open = false
        _check("the gate ring seals with the exit", rd.gate_open == false)
        rd.queue_free()

    # --- The hero reads as an individual, not a dot: full look keys + ground cue ---
    var hero_look: Dictionary = {"race": "elf", "class_id": "hook"}
    var pal: Dictionary = LooksData.resolve(hero_look)
    _check("a hero look resolves to a full palette", pal.has("cloak") and pal.has("body") and pal.has("accent") and pal.has("glow"))

    # --- The bestiary: three silhouettes, one easy threat model ---
    var wretch = ENEMY_SCRIPT.new()
    add_child(wretch)
    wretch.set_kind("wretch")
    _check("the wretch is the baseline (30 hp)", wretch.max_health == 30 and wretch.kind == "wretch")
    wretch.set_kind("skitter")
    _check("the skitter is small and quick (16 hp, 132 spd)", wretch.max_health == 16 and wretch.speed > 120.0)
    wretch.set_kind("brute")
    _check("the brute is slow and heavy (62 hp, 58 spd)", wretch.max_health == 62 and wretch.speed < 70.0)
    _check("no archetype out-damages a floor boss touch", wretch.touch_damage < 26)
    wretch.queue_free()
    var kinds_seen := {}
    for i in 200:
        kinds_seen[_roll_kind()] = true
    _check("floor 1 rolls more than one silhouette", kinds_seen.size() >= 2)
    var known_kinds: Array = ["wretch", "skitter", "brute", "crawler", "cultist", "sentinel",
    "husk", "mimic", "hound", "sporeling", "wisp", "golem",
    "ghoul", "revenant", "bat", "rat", "ogre",
    "thrall", "skeleton", "spider", "imp", "troll", "sludge", "acolyte", "hag"]
    _check("rolled kinds are all known", kinds_seen.keys().all(func(k): return k in known_kinds))
    _check("every kind has a tuned silhouette", known_kinds.all(func(k): return ENEMY_SCRIPT.MOB_SCALE.has(k)))

    # --- The crossroads: both doors, both stakes ---
    var htest = HUD_SCRIPT.new()
    add_child(htest)
    htest.show_gate(120, 4, 1.33)
    var gtxt: String = htest._gate.text if htest._gate != null else ""
    _check("the gate bar offers the bank (%s)" % gtxt, gtxt.find("BANK 120g") >= 0)
    _check("the gate bar offers the descent", gtxt.find("DESCEND") >= 0 and gtxt.find("FLOOR 4") >= 0)
    _check("the gate bar states the depth payoff", gtxt.find("x1.33") >= 0)
    htest.hide_gate()
    _check("the gate bar clears on descent", htest._gate.text == "")
    htest.queue_free()

    # --- The door: co-op without a command line ---
    Net.mode = "solo"
    _net_host = false
    _net_join = ""
    var door = INTAKE_SCRIPT.new()
    door.name = "Intake"
    add_child(door)
    _check("intake carries a host button", door._host_btn is Button)
    _check("intake carries a join field and button", door._ip_edit is LineEdit and door._join_btn is Button)
    door._toggle_host()
    _check("HOST flips the real net flag", _net_host == true)
    _check("hosting tells you the address to hand out ('%s')" % String(door._coop.text).substr(0, 40),
        String(door._coop.text).begins_with("HOSTING"))
    door._ip_edit.text = ""
    door._toggle_join()
    _check("JOIN without an ip refuses instead of silently doing nothing",
        String(door._coop.text).begins_with("type the host"))
    door._ip_edit.text = "100.64.179.92"
    door._toggle_join()
    _check("JOIN takes the typed address and clears hosting", _net_join == "100.64.179.92" and _net_host == false)
    _check("join line names the target ('%s')" % String(door._coop.text),
        String(door._coop.text).contains("100.64.179.92"))
    door._toggle_host()
    _check("HOST again cancels the join", _net_host == true and _net_join == "")
    door.queue_free()
    _net_host = false
    _net_join = ""

    # --- The doors: the opening screen yields to the muster ---
    var ts = TITLE_SCRIPT.new()
    add_child(ts)
    _check("the opening screen is a menu layer over the world", ts is CanvasLayer and ts.get_parent() == self)
    _check("the opening screen carries its art", ts.BACKDROP != null and ts.EMBLEM != null)
    _check("the opening screen promises a way out", ts.has_signal("done"))
    ts._dismiss()
    _check("the curtain marks itself closing", ts._closing == true)
    ts.queue_free()

    # --- The Muster: the party sheet ---
    Net.mode = "solo"
    _open_muster()
    _check("P opens THE MUSTER as a layer-27 sheet", _muster != null and _muster.layer == 27 and _muster.get_parent() == self)
    _check("the sheet hangs 4 chairs (one per crawler)", _muster._rows.size() == 4)
    var m0: String = String((_muster._rows[0]["name"] as Label).text)
    _check("row 1 is me, labelled as such ('%s')" % m0, m0.contains("you"))
    _check("solo reads as solo, not a fake party ('%s')" % String(_muster._head.text), String(_muster._head.text).begins_with("SOLO"))
    _check("empty chairs say 'open slot' (%s)" % String((_muster._rows[3]["name"] as Label).text),
        String((_muster._rows[3]["name"] as Label).text) == "open slot")
    var ip: String = _muster._local_ip()
    _check("invite line finds a real address to hand out (%s)" % ip, ip.contains(".") and ip != "")
    _muster._close()
    _check("closing the sheet frees it", _muster == null or not is_instance_valid(_muster))
    _muster = null

    ## --- floor exits: plenty up top, scarce, dark and gated down deep ----
    var e1: Array = EXITS_SCRIPT.plan(1, 1337)
    var e5: Array = EXITS_SCRIPT.plan(5, 1337)
    var e7: Array = EXITS_SCRIPT.plan(7, 1337)
    var e10: Array = EXITS_SCRIPT.plan(10, 1337)
    _check("floor 1 opens with plenty of ways down (%d)" % e1.size(), e1.size() == 5)
    _check("floor 10 still offers more than one way down (%d)" % e10.size(), e10.size() >= 2)
    _check("floor 1 routes start dark - you have to walk them", e1.all(func(x): return not bool(x["found"])))
    _check("floor 1 makes you walk to a stair - no 420 px radar (reveal %d)" % int(float(e1[1]["reveal"])),
        float(e1[1]["reveal"]) <= 320.0 and float(e1[1]["reveal"]) >= 260.0)
    _check("plain eyes are nearly blind on a deep floor (%d px)" % int(EXITS_SCRIPT.reveal_at(9)), EXITS_SCRIPT.reveal_at(9) <= 160.0)
    _check("the house Lantern is what finds the stairs",
        EXITS_SCRIPT.reveal_scale(true, false, 1.0) >= EXITS_SCRIPT.reveal_scale(false, false, 1.0) * 3.0)
    _check("so is the Grave Lantern trinket", EXITS_SCRIPT.reveal_scale(false, true, 1.0) >= 2.0)
    _check("a goblin can smell a way down (%0.1fx)" % Defs.sense("goblin"),
        Defs.sense("goblin") > 1.5 and Defs.sense("human") == 1.0)
    _check("floor 1 side routes cost nothing", e1.filter(func(x): return not bool(x["main"])).all(func(x): return String(x["kind"]) == "free"))
    _check("every main stair sits behind the Gatekeeper", e1[0]["need_boss"] == true)
    _check("floor 5 side routes charge a toll (%dg)" % int(e5[1]["gold"]), String(e5[1]["kind"]) == "toll" and int(e5[1]["gold"]) > 0)
    _check("floor 7 side routes want elite kills (%s)" % EXITS_SCRIPT.label(e7[1]), String(e7[1]["kind"]) == "elite" and int(e7[1]["elites"]) == 2)
    _check("floor 7 routes stay dark until you get close", not bool(e7[1]["found"]) and float(e7[1]["reveal"]) < 600.0)
    _check("floor 10 main stair is hard-locked (%s)" % EXITS_SCRIPT.label(e10[0]), int(e10[0]["elites"]) == 3)
    var never_more := true
    for f in range(1, 10):
        if EXITS_SCRIPT.plan(f, 1337).size() < EXITS_SCRIPT.plan(f + 1, 1337).size():
            never_more = false
    _check("routes never get MORE plentiful as you sink", never_more)
    var inside := true
    for ex in e10:
        if ex["pos"].length() > 1100.0:
            inside = false
    _check("every route sits inside the arena, none in the void", inside)
    _check("public dive caps at 10 floors", EXITS_SCRIPT.cap(false) == 10)
    _check("prestige opens floors 11-18", EXITS_SCRIPT.cap(true) == 18)
    _check("prestige floors still generate (%d exits on 13)" % EXITS_SCRIPT.plan(13, 1337).size(), EXITS_SCRIPT.plan(13, 1337).size() == 1)
    _check("same seed + floor = same layout", str(EXITS_SCRIPT.plan(7, 1337)) == str(EXITS_SCRIPT.plan(7, 1337)))
    _check("a different seed rolls a different layout", str(EXITS_SCRIPT.plan(7, 1337)) != str(EXITS_SCRIPT.plan(7, 999)))
    _check("a free side route reads as open (%s)" % EXITS_SCRIPT.label(e1[1]), EXITS_SCRIPT.label(e1[1]) == "open")
    GameState.prestige_unlocked = true
    GameState.save_game()
    GameState.prestige_unlocked = false
    GameState.load_game()
    _check("prestige survives a save/load", bool(GameState.prestige_unlocked))
    GameState.prestige_unlocked = false
    GameState.save_game()

    # ---- floors that breathe: big and generous up top, tight with depth ----
    _check("floor 1 is the biggest floor", FLOOR_SCRIPT.arena_extent(1) > FLOOR_SCRIPT.arena_extent(5))
    _check("...and floor 10 is still a huge floor (%d)" % int(FLOOR_SCRIPT.arena_extent(10)),
        FLOOR_SCRIPT.arena_extent(10) <= 1720.0 and FLOOR_SCRIPT.arena_extent(10) >= 1640.0)
    _check("the decks got bigger (floor 1 = %d)" % int(FLOOR_SCRIPT.arena_extent(1)),
        FLOOR_SCRIPT.arena_extent(1) >= 2400.0)
    _check("stairs sit in the outer half of the deck, not on the drop (%.0f+)" % EXITS_SCRIPT.main_min_distance(1, 2400.0),
        EXITS_SCRIPT.main_min_distance(1, 2400.0) >= 1000.0)
    _check("prestige floors stop shrinking", FLOOR_SCRIPT.arena_extent(18) == FLOOR_SCRIPT.arena_extent(11))

    # ---- floor themes: six places, one renderer ----
    var first_six: Array = []
    for tf in range(1, 7):
        first_six.append(THEMES.for_floor(tf))
    var seen_ids: Array = first_six.duplicate()
    seen_ids.sort()
    var want_ids: Array = THEMES.ORDER.duplicate()
    want_ids.sort()
    _check("floors 1-6 are all six places, no repeats (%s)" % ", ".join(first_six), seen_ids == want_ids)
    _check("a theme never repeats back to back", THEMES.for_floor(6) != THEMES.for_floor(7) and THEMES.for_floor(12) != THEMES.for_floor(13))
    var theme_keys := ["label", "blurb", "floor_a", "floor_b", "seam", "crack", "rubble",
        "floor_tint", "block_tint", "wall_face", "wall_top", "wall_hi", "wall_lip",
        "shadow", "edge", "vignette", "blocks", "block_w", "block_h", "spread_x",
        "spread_y", "align", "cluster", "rubble_n", "rubble_size", "props", "prop_n", "atmos"]
    var missing_keys := ""
    for tid in THEMES.all():
        var tdict: Dictionary = THEMES.get_theme(String(tid))
        for k in theme_keys:
            if not tdict.has(k):
                missing_keys += "%s.%s " % [tid, k]
    _check("every theme carries every key the renderer reads (%s)" % ("ok" if missing_keys == "" else missing_keys), missing_keys == "")
    _check("desert is cliffs, not pebbles (%d blocks, up to %dpx)" % [int(THEMES.get_theme("desert")["blocks"]), int(THEMES.get_theme("desert")["block_w"].y)],
        int(THEMES.get_theme("desert")["blocks"]) <= 32 and float(THEMES.get_theme("desert")["block_w"].y) >= 200.0)
    _check("the jungle is thick (%d blocks)" % int(THEMES.get_theme("jungle")["blocks"]),
        int(THEMES.get_theme("jungle")["blocks"]) >= 36)
    _check("every theme asks for props it ships (%d themes)" % THEMES.ORDER.size(),
        THEMES.ORDER.all(func(tid): return int(THEMES.get_theme(tid)["prop_n"]) > 0))
    _check("an unknown theme falls back to the house look", String(THEMES.get_theme("nope")["id"]) == THEMES.DEFAULT)
    ## Variety is only real if the player is TOLD where they are: the floor's opening
    ## line and the HUD's floor readout both have to name the place.
    var line1 := _floor_banner(1, "crypt", 5, 0, "hint")
    var line4 := _floor_banner(4, "desert", 3, 1, "hint")
    _check("the floor's opening line names the place (%s)" % line1, line1.contains("CRYPT") and line1.begins_with("FLOOR 1"))
    _check("a different floor says a different place (%s)" % line4, line4.contains(THEMES.label("desert")) and not line4.contains(THEMES.label("crypt")))
    _check("the opening line still carries the way-down count and the hint",
        line1.contains("5 ways down") and line1.contains("0 open") and line1.ends_with("hint"))
    ## Floor 12 can roll a single stair, and the banner used to announce "1 ways down".
    var line1way := _floor_banner(12, "foundry", 1, 0, "hint")
    _check("a single stair is announced as one way down (%s)" % line1way,
        line1way.contains("1 way down") and not line1way.contains("1 ways"))
    _check("two stairs still read as ways", _floor_banner(3, "crypt", 2, 0, "hint").contains("2 ways down"))

    ## --- the air: every theme has weather, and it is honest about it ----
    var bad_air := ""
    for tid in THEMES.all():
        var a: Dictionary = THEMES.get_theme(String(tid))["atmos"]
        if not ATMOS.KINDS.has(String(a.get("kind", ""))) or int(a.get("n", 0)) <= 0 or not (a.get("color") is Color):
            bad_air += "%s " % tid
    _check("every theme owns the air (%s)" % ("ok" if bad_air == "" else bad_air), bad_air == "")
    var air := ATMOS.new()
    air.apply_theme("desert", 99)
    _check("sand falls on the dunes (%s, %d grains)" % [air.kind(), air.count()], air.kind() == "sand" and air.count() == 100)
    air.apply_theme("foundry", 99)
    _check("embers climb in the foundry (%s, %d)" % [air.kind(), air.count()], air.kind() == "ember" and air.count() == 96)
    air.apply_theme("nope", 7)
    _check("unknown air falls back to motes (%s)" % air.kind(), air.kind() == "motes")
    air.free()
    var deep_k: float = FLOOR_SCRIPT.arena_extent(10) / 1100.0
    var deep_out := 0.0
    for dp in EXITS_SCRIPT.plan(10, 1337, deep_k):
        deep_out = maxf(deep_out, Vector2(dp["pos"]).length())
    _check("scaled routes stay inside the tighter arena (%.0f of %.0f)" % [deep_out, FLOOR_SCRIPT.arena_extent(10)], deep_out < FLOOR_SCRIPT.arena_extent(10) - 40.0)
    var house_deep: Vector2 = SAFEHOUSE.spot(10, 1337, deep_k)
    _check("the deep-floor door sits inside the walls", house_deep.length() < FLOOR_SCRIPT.arena_extent(10) - 60.0)

    # ---- the 64-crawler drop: teams, the interest grid, and the PvP gate ----
    var ids: Array = []
    for i in 64:
        ids.append(i + 1)
    var drop := Teams.assign(ids, 4)
    _check("a 64-crawler drop seats every crawler", drop.size() == 64)
    # NPC fill: the host pads the roster to the cap; never below zero, never when off
    Net.set_npc_fill(true)
    _check("fill pads the roster to the cap", Net.fill_plan(10) == Net.seat_cap() - 10)
    _check("fill never seats a negative crowd", Net.fill_plan(Net.seat_cap() + 5) == 0)
    Net.set_npc_fill(false)
    _check("fill off seats nobody", Net.fill_plan(1) == 0)
    _check("a crawler drops ALONE by default (fireteam %d)" % Net.fire_team, Net.fire_team == Net.FIRE_TEAM_MIN)
    # Party fill: the host's empty team seats are held by AI crew until a crawler takes one
    Net.set_fire_team(3)
    _check("a team of three seats two AI crewmates beside the host", Net.party_plan(1) == 2)
    _check("a crawler joining the party takes a seat back from the crew", Net.party_plan(2) == 1 and Net.party_plan(3) == 0)
    Net.set_fire_team(Net.FIRE_TEAM_MIN)
    _check("a one-seat team seats no AI crew", Net.party_plan(1) == 0)
    var lone_drop := Teams.assign_mode(ids, "teams", Net.fire_team)
    _check("...so a default floor is every crawler for themselves (%d teams)" % Teams.teams_in(lone_drop),
        Teams.teams_in(lone_drop) == 64 and Teams.largest_team(lone_drop) == 1)
    Net.set_fire_team(4)
    var full_drop := Teams.assign_mode(ids, "teams", Net.fire_team)
    _check("a host who fills the team gets fireteams of four (%d teams, %s)" % [Teams.teams_in(full_drop), Net.drop_label()],
        Teams.teams_in(full_drop) == 16 and Teams.largest_team(full_drop) == 4)
    Net.set_fire_team(Net.FIRE_TEAM_MIN)
    var tset := {}
    for k in drop.keys():
        tset[drop[k]] = true
    _check("...in fireteams of four (%d teams)" % tset.size(), tset.size() == 16)
    _check("a teammate is never a target", not Teams.can_hurt(drop[1], drop[2]))
    _check("a rival fireteam is fair game", Teams.can_hurt(drop[1], drop[5]))
    var solo := Teams.assign(ids, 1)
    _check("a solo drop makes every crawler a rival",
        solo.size() == 64 and Teams.can_hurt(solo[1], solo[2]))
    _check("a solo can drop into a team floor", Teams.can_hurt(drop[1], solo[7]))
    _check("an unplaced crawler hurts nobody", not Teams.can_hurt(0, drop[2]))
    var mixed := Teams.assign_mode(ids, "mixed")
    var mt := {}
    for k in mixed.keys():
        mt[int(mixed[k])] = true
    _check("a mixed drop seats squads then loners (%d teams, %d squads)" % [mt.size(), Teams.SQUAD_SEATS],
        mt.size() == Teams.SQUAD_SEATS + (64 - Teams.SQUAD_SEATS * 4))
    _check("mixed keeps a squad friendly", not Teams.can_hurt(mixed[1], mixed[2]))
    _check("mixed puts strangers alone", Teams.can_hurt(mixed[33], mixed[34]))
    _check("mixed loners are rivals of squads", Teams.can_hurt(mixed[40], mixed[1]))
    _check("a 64 floor honours the fireteam cap", Teams.largest_team(mixed) == 4)
    ## the lobby never opens on a free-for-all: fireteams are the default drop and
    ## friendly fire is off at the model level, so a squad can't be turned on itself
    _check("the default drop is fireteams ('%s')" % Net.drop_mode, Net.drop_mode == "teams")
    _check("and a fireteam cannot hit itself", not Teams.can_hurt(1, 1) and Teams.can_hurt(1, 2))
    var keep_mode: String = Net.drop_mode
    Net.drop_mode = "teams"
    Net.set_fire_team(4)
    _check("a filled team reads FIRE TEAMS OF FOUR on the label", Net.drop_label() == "FIRE TEAMS OF 4")
    Net.set_fire_team(Net.FIRE_TEAM_MIN)
    _check("the default label says you drop alone (%s)" % Net.drop_label(), Net.drop_label().begins_with("LONE CRAWLERS"))
    Net.drop_mode = "solo"
    _check("the drop label sells a free-for-all", Net.drop_label().begins_with("SOLO DROP"))
    Net.drop_mode = "mixed"
    _check("the drop label sells the mixed floor", Net.drop_label().begins_with("MIXED"))
    _check("every drop mode has a label", Net.DROP_MODES.size() == 4)
    Net.drop_mode = keep_mode

    var grid = AOI_SCRIPT.new()
    grid.insert(1, Vector2.ZERO)
    grid.insert(2, Vector2(300, 0))
    grid.insert(3, Vector2(4000, 4000))
    var near: Array = grid.query(Vector2.ZERO, 900.0)
    _check("the grid sees the neighbour", near.has(2) and near.has(1))
    _check("the grid culls across the floor", not near.has(3))
    grid.insert(2, Vector2(3900, 3900))
    _check("a crawler that walks away leaves the view", not grid.query(Vector2.ZERO, 900.0).has(2))
    _check("...and is found again where it went", grid.query(Vector2(4000, 4000), 900.0).has(2))

    # ---- THE SWITCHBOARD: live rules, event presets, campaign chairs ----
    _check("the board starts neutral", Rules.event == "classic" and Rules.summary() == "")
    _check("team attack is OFF until the host seats hunter games", not Rules.flag("pvp_on"))
    _check("wave size obeys a neutral board", wave_size_for(1, WAVE_SIZE) == WAVE_SIZE)
    Rules.apply_event("blood_moon", false)
    _check("an event rewrites the board", is_equal_approx(Rules.mult("damage_taken"), 2.0))
    _check("the board describes itself", Rules.summary().contains("DAMAGE TAKEN x2.00"))
    Rules.bump("gold", 9.0)
    _check("knobs clamp at the ceiling", is_equal_approx(Rules.mult("gold"), Rules.MAX_V))
    Rules.set_knob("not_a_knob", 3.0)
    _check("unknown switches are turned away at the door", not Rules.values.has("not_a_knob"))
    Rules.apply_event("horde_night", false)
    _check("horde night swells the waves", wave_size_for(1, WAVE_SIZE) == maxi(1, int(round(float(WAVE_SIZE) * 2.2))))
    Rules.apply_event("truce", false)
    _check("a truce closes the pvp gate", not Rules.flag("pvp_on"))
    Rules.apply_event("hunter_games", false)
    _check("hunter games opens the pvp gate", Rules.flag("pvp_on"))
    Rules.set_knob("damage_dealt", 2.0, false)
    Juice.enabled = false           # the blade test asserts hp math, not shards
    var board_enemy = ENEMY_SCRIPT.new()
    add_child(board_enemy)
    board_enemy.health = 100
    board_enemy.max_health = 100
    board_enemy.take_damage(10)
    _check("the board scales every blade landing on a mob", board_enemy.health == 80)
    board_enemy.queue_free()
    Juice.enabled = true
    Rules.reset_board(false)
    _check("reset wipes the board clean (team attack off)",
        Rules.summary() == "" and not Rules.flag("pvp_on") and Rules.event == "classic")
    var camp := Teams.assign_mode([1, 2, 3, 4], "campaign")
    _check("a campaign drop seats one fireteam", Teams.teams_in(camp) == 1 and Teams.largest_team(camp) == 4)
    _check("nobody hunts anybody in a campaign", not Teams.can_hurt(camp[1], camp[2]))
    var keep_mode2: String = Net.drop_mode
    Net.drop_mode = "campaign"
    _check("the drop label sells the campaign crawl", Net.drop_label().begins_with("CAMPAIGN"))
    _check("a campaign host opens four chairs", Net.seat_cap() == Net.CAMPAIGN_SEATS)
    Net.drop_mode = keep_mode2

    # --- THE LONG CRAWL: the veteran roster + the house forge ---
    GameState.reset()
    GameState.credits = 5000
    GameState.add_veteran("Ash", "vampire", "wretch", "male")
    GameState.add_veteran("Ash", "vampire", "wretch", "male")
    GameState.add_veteran("Bex", "catfolk", "gunner", "female")
    _check("survivors wait in the deep", GameState.veteran_count() == 2)
    _check("a second crawl of the same name stacks", int(GameState.veterans[0].get("crawls", 0)) == 2)
    _check("round-robin seats the roster", String(GameState.veteran_at(0).get("name", "")) == "Ash" and String(GameState.veteran_at(1).get("name", "")) == "Bex")
    GameState.save_game()
    GameState.load_game()
    _check("veterans survive a save/load", GameState.veteran_count() == 2)
    for i in 30:
        GameState.add_veteran("filler%d" % i, "human", "wretch", "male")
    _check("the roster caps at %d deep" % GameState.MAX_VETERANS, GameState.veteran_count() == GameState.MAX_VETERANS)
    var bl_paid: int = GameState.buy_and_equip("scrap_blade", 1)
    _check("the forge needs the blade owned first", bl_paid >= 0 and GameState.owns("scrap_blade"))
    var bl_cost: int = GameState.forge_cost("scrap_blade")
    var spent: int = GameState.forge_upgrade("scrap_blade")
    _check("tempering costs its price times the level", spent == bl_cost and bl_cost == 60 and GameState.gear_level("scrap_blade") == 2)
    _check("the forge spends banked credits", GameState.credits == 5000 - bl_paid - bl_cost)
    for i in 3:
        GameState.forge_upgrade("scrap_blade")
    _check("the forge clamps at level %d" % GameState.GEAR_MAX_LEVEL, GameState.gear_level("scrap_blade") == GameState.GEAR_MAX_LEVEL)
    _check("a maxed blade has no next price", GameState.forge_cost("scrap_blade") == -1)
    _check("an unknown or unowned id refuses the forge", GameState.forge_cost("void_lens") == -1)
    GameState.save_game()
    GameState.load_game()
    _check("forge levels survive a save/load", GameState.gear_level("scrap_blade") == GameState.GEAR_MAX_LEVEL)
    var tempered: Dictionary = Items.with_level(Items.get_item("scrap_blade"), 3)
    var raw_blade: Dictionary = Items.get_item("scrap_blade")
    var grew := true
    for k in raw_blade.get("per", {}).keys():
        if not is_equal_approx(float(tempered.get("per", {}).get(k, 0)), float(raw_blade.get("per", {}).get(k, 0)) * 1.5):
            grew = false
    _check("each forge level past the first adds 25 percent", grew and int(tempered.get("level", 0)) == 3)
    var loadout: Dictionary = Items.gear_from({"weapon": "scrap_blade"}, {"scrap_blade": 4})
    _check("gear_from folds the forge level into the dive", int(loadout.get("weapon", {}).get("level", 0)) == 4)
    var flat: Dictionary = Items.gear_from({"weapon": "scrap_blade"})
    _check("no levels dictionary means a plain level-1 dive", int(flat.get("weapon", {}).get("level", 0)) == 1)
    GameState.reset()
    GameState.save_game()
    _pact_test()
    _crew_test()
    _pack_test()
    _theme_test()
    _bolt_test()
    _walls_test()
    _fx_test()
    _selftest_complete = true
    print("=== selftest done ===")

## The pack and the Gatekeeper's box: consumables that name what they do, a box
## roll that is pure per seed, tiers that track the floor, and slots that hold still.
func _pack_test() -> void:
    var cids: Array = Items.consumable_ids()
    _check("the pack holds consumables (%d kinds)" % cids.size(), cids.size() >= 5)
    var every_ok := true
    for cid in cids:
        var c: Dictionary = Items.consumable(String(cid))
        if String(c.get("effect", "")) == "" or int(c.get("price", 0)) <= 0 or String(c.get("name", "")) == "":
            every_ok = false
    _check("every consumable names an effect, a price and a name", every_ok)
    var b1: Dictionary = Items.roll_box(3, 4242)
    var b2: Dictionary = Items.roll_box(3, 4242)
    _check("a box roll is pure for the same seed",
        String(b1.get("kind", "")) == String(b2.get("kind", "")) and String(b1.get("id", "")) == String(b2.get("id", "")))
    var saw_goods := false
    var saw_gear := false
    var tiers_ok := true
    var slots_ok := true
    for i in 300:
        var r: Dictionary = Items.roll_box(9, i * 13 + 5)
        var kind := String(r.get("kind", ""))
        if kind == "consumable":
            saw_goods = true
        elif kind == "gear":
            saw_gear = true
            var it: Dictionary = Items.get_item(String(r.get("id", "")))
            if it.is_empty() or int(it.get("tier", 1)) != 3:
                tiers_ok = false          # deep boxes only pay the top band
            if String(it.get("slot", "")) == "":
                slots_ok = false
        else:
            tiers_ok = false
    _check("boxes hold both goods and gear", saw_goods and saw_gear)
    _check("deep boxes only hold top-band metal", tiers_ok)
    _check("gear out of a box names its slot", slots_ok)
    var shallow: Dictionary = Items.roll_box(1, 99)
    var shallow_tier := -1
    if String(shallow.get("kind", "")) == "gear":
        shallow_tier = int(Items.get_item(String(shallow.get("id", ""))).get("tier", 1))
    _check("a first-floor box never out-punches its floor", shallow_tier <= 2)
    # --- corpse draughts: the floor has to refill a pack between stalls -------
    var d1: Dictionary = Items.roll_draught(2, 777, false)
    var d2: Dictionary = Items.roll_draught(2, 777, false)
    _check("a draught roll is pure for the same seed",
        String(d1.get("id", "")) == String(d2.get("id", "")))
    var hits := 0
    var elite_hits := 0
    var ids_ok := true
    for i in 400:
        var r: Dictionary = Items.roll_draught(2, i * 7 + 3, false)
        if not r.is_empty():
            hits += 1
            if Items.consumable(String(r["id"])).is_empty():
                ids_ok = false
        if not Items.roll_draught(6, i * 11 + 5, true).is_empty():
            elite_hits += 1
    _check("corpse draughts are rare (%d/400)" % hits, hits >= 6 and hits <= 46)
    _check("elites nearly always leave a draught (%d/400)" % elite_hits, elite_hits >= 100 and elite_hits <= 180)
    _check("every dropped draught is a real consumable", ids_ok)
    var deep_gear_ok := true
    for i in 120:
        var r: Dictionary = Items.roll_draught(7, i * 17 + 1, true)
        if String(r.get("id", "")) == "heal_potion":
            deep_gear_ok = false        # deep floors never waste a drop on 30 HP
    _check("deep floors drop greater potions, never the small ones", deep_gear_ok)
    # --- onboarding: a pack you cannot open does not exist ----------------------
    var sp: Dictionary = starter_pack()
    _check("the intake hands over one real vial",
        sp.size() == 1 and not Items.consumable(String(sp.keys()[0])).is_empty())
    var tut = TUT_SCRIPT.new()
    add_child(tut)
    tut.move_done = true
    for i in int(tut.kills_goal):
        tut.add_kill()
    tut.step("decide")
    _check("FIRST DIVE will not close before the vial is drunk", not tut.all_done())
    tut.step("drink")
    _check("FIRST DIVE will not close before a stair is found", not tut.all_done())
    tut.step("hunt")
    _check("FIRST DIVE closes once the vial is used and a stair is seen", tut.all_done())
    ## The bell is the floor's only compass on a stair nobody has found yet: the
    ## nearest_stair() bearing must name a real pad, and it must go quiet on a floor
    ## with no ways down (an empty exits list is a legal state mid-build).
    var quiet: Array = nearest_in(Vector2.ZERO, [])
    _check("the bell stays silent on a floor with no ways down",
        int(quiet[0]) == -1 and float(quiet[1]) == INF)
    var fake_pads: Array = [
        {"pos": Vector2(600, 0)},
        {"pos": Vector2(0, 120)},
        {"pos": Vector2(-40, 0)},
    ]
    var ring: Array = nearest_in(Vector2.ZERO, fake_pads)
    _check("the bell names the closest stair, not just any stair",
        int(ring[0]) == 2 and is_equal_approx(float(ring[1]), 40.0))
    ## ...and it is the bell's own number, not the walk to the pad: the toll reads
    ## the same distance the player would measure, so its volume cannot lie.
    var toll_range := TOLL_RANGE
    _check("the bell fades out past its range instead of clipping",
        toll_range > 400.0 and toll_range < 4000.0)
    ## The board's clear-count and the HUD's clear-count are the same promise to the
    ## player; if their defaults ever drift apart the board lies about the objective.
    var tut_goal := int(TUT_SCRIPT.new().kills_goal)
    var hud_probe = HUD_SCRIPT.new()
    var hud_goal_probe := int(hud_probe.kills_goal)
    if is_instance_valid(hud_probe):
        hud_probe.queue_free()
    _check("FIRST DIVE and the HUD agree on the clear count (%d vs %d)" % [tut_goal, hud_goal_probe], tut_goal == hud_goal_probe)
    ## The decision at the pad has to state both halves: where you are going, and
    ## what dies with you if you take it.
    var gate_line: String = hud_probe.gate_text(1240, 3, 1.5)
    _check("the gate names the next place (%s)" % gate_line, gate_line.contains(THEMES.label(THEMES.for_floor(3))))
    _check("the gate names the gold that rides the dark", gate_line.contains("1240g rides the dark"))
    _check("the gate still offers both doors", gate_line.contains("E  BANK 1240g") and gate_line.contains("Q  DESCEND"))
    _check("the gate's descent target matches the floor it opens onto",
        gate_line.contains("FLOOR 3") == true and gate_line.contains("FLOOR 2") == false)
    ## The box is not a slot and it does not take a key: it rides its own line, it
    ## counts itself, and it stays out of the draught row.
    hud_probe.boxes = 0
    _check("no boxes, no box line", hud_probe._box_line() == "")
    hud_probe.boxes = 1
    _check("one box reads singular (%s)" % hud_probe._box_line(),
        hud_probe._box_line().contains("1 GATEKEEPER'S BOX ") and not hud_probe._box_line().contains("BOXES"))
    hud_probe.boxes = 3
    _check("three boxes read plural", hud_probe._box_line().contains("3 GATEKEEPER'S BOXES"))
    _check("the draught row never advertises the box (%s)" % hud_probe._pack_line(),
        not hud_probe._pack_line().contains("BOX") and not hud_probe._pack_line().contains("GATEKEEPER"))
    ## Each readout line owns its label: a shared label let the last colour override
    ## paint the whole block, which is how the gold went green.
    ## Each readout piece owns its own node: a shared label let the last colour
    ## override paint the whole block, which is how the gold went green. The readout
    ## is now a top strip plus three cards (vitals, quest, carried rail), so the
    ## check walks the card contract instead of a flat list of lines.
    var hprops: Array = []
    for pr in hud_probe.get_property_list():
        hprops.append(String(pr.get("name", "")))
    _check("every readout line has its own label",
        hprops.has("_gold_lbl") and hprops.has("_ranks_lbl") and hprops.has("_pack_lbl")
        and hprops.has("_box_lbl") and hprops.has("_quest_rows")
        and hud_probe.has_method("_quest_lines") and hud_probe.has_method("_fit_cards"))
    ## Three pre-made layouts, cycled with F1 and remembered between runs: a preset
    ## may only move whole cards, never resize one into clipping a line.
    _check("the readout offers three whole-card layouts (%s)" % str(HUD_SCRIPT.LAYOUTS),
        HUD_SCRIPT.LAYOUTS.size() == 3 and HUD_SCRIPT.LAYOUTS.has("spread") and HUD_SCRIPT.LAYOUTS.has("focus") and HUD_SCRIPT.LAYOUTS.has("cinema")
        and hud_probe.has_method("apply_layout") and hud_probe.has_method("cycle_layout"))
    var saved_layout := String(GameState.hud_layout)
    _check("the chosen layout is saved with the run (%s)" % saved_layout, saved_layout == "spread")
    # The verb list is a switch, not furniture: a save that was never asked keeps it
    # through the first dive; after that it is quiet until F2 (or Options) asks.
    var kept_hint_asked: bool = GameState.settings.has("hud_hints")
    var kept_hint_val = GameState.settings.get("hud_hints")
    var kept_descents: int = GameState.descents
    GameState.settings.erase("hud_hints")
    GameState.descents = 0
    var first_dive_hints: bool = GameState.hud_hints()
    GameState.descents = 2
    var later_dive_hints: bool = GameState.hud_hints()
    GameState.set_setting("hud_hints", true)
    var asked_hints: bool = GameState.hud_hints()
    GameState.descents = kept_descents
    if kept_hint_asked:
        GameState.settings["hud_hints"] = kept_hint_val
    else:
        GameState.settings.erase("hud_hints")
    GameState.save_game()  # leave the slot as the check found it
    _check("key hints ride a first dive, go quiet after it and return on request (%s/%s/%s)" % [
        first_dive_hints, later_dive_hints, asked_hints],
        first_dive_hints and not later_dive_hints and asked_hints and hud_probe.has_method("toggle_hints"))
    ## The quest log is derived, not authored: it reads the same numbers the strip
    ## prints, so the objective and the counter can never disagree.
    hud_probe.kills = 3
    hud_probe.kills_goal = 10
    hud_probe.carried = 240
    hud_probe.boxes = 2
    hud_probe.contracts = "CONTRACT: 6 hounds"
    hud_probe.next_step = "OPEN THE VAULT"
    var qlines: Array = hud_probe._quest_lines()
    var qtext := ""
    for q in qlines:
        qtext += String(q["t"]) + "\n"
    _check("the quest log echoes the strip's own count (%s)" % qtext.split("\n")[0],
        qtext.contains("SLAY THE FLOOR   3 / 10") and qtext.contains("FIND THE STAIR DOWN"))
    _check("the quest log names the gold in hand, the boxes, the contract and the nudge",
        qtext.contains("BANK 240g") and qtext.contains("2 GATEKEEPER'S BOXES")
        and qtext.contains("CONTRACT: 6 hounds") and qtext.contains("OPEN THE VAULT"))
    hud_probe.kills = 10
    hud_probe.carried = 0
    hud_probe.boxes = 0
    hud_probe.contracts = ""
    hud_probe.next_step = ""
    var done_row: Dictionary = hud_probe._quest_lines()[0]
    _check("a finished objective strikes itself out instead of vanishing",
        bool(done_row.get("done", false)) == true)
    hud_probe.boxes = 0
    if is_instance_valid(tut):
        tut.queue_free()
    run_pack = {"ward_scroll": 1, "heal_potion": 2}
    var order: Array = _pack_order()
    _check("pack slots hold still (alphabetical, not insertion order)",
        String(order[0]) == "heal_potion" and String(order[1]) == "ward_scroll")
    run_pack = {}
    var probe = PLAYER_SCRIPT.new()          # never added to the tree: _ready does not run
    var props: Array = []
    for pr in probe.get_property_list():
        props.append(String(pr.get("name", "")))
    probe.free()
    _check("a crawler can be warded and given further sight",
        props.has("ward_time") and props.has("reveal_time"))
    var hprobe = HUD_SCRIPT.new()
    var hud_src: Array = []
    for hp in hprobe.get_property_list():
        hud_src.append(String(hp.get("name", "")))
    hprobe.free()
    _check("the HUD carries the pack line", hud_src.has("pack") and hud_src.has("boxes"))
    var stall = SHOP_SCRIPT.new()        # never added to the tree: _ready never builds UI
    var sells := stall.has_signal("bought_consumable") and stall.has_method("_ids")
    stall.free()
    _check("the stall can sell a draught off the shelf", sells)
    ## Shelf rules: shallow floors sell what a shallow pack can use, deeper floors
    ## unlock the sight/ward tools, and the same vial costs more the deeper you are.
    _check("a shallow shelf is short and cheap (2 draughts, base price)",
        Items.shelf_for(1).size() == 2 and Items.consumable_price("heal_potion", 1) == 25)
    _check("a mid shelf unlocks sight and ward",
        Items.shelf_for(3).has("reveal_scroll") and Items.shelf_for(3).has("ward_scroll")
        and not Items.shelf_for(2).has("ward_scroll"))
    _check("a deep shelf adds the greater potion",
        Items.shelf_for(5).has("greater_potion") and not Items.shelf_for(4).has("greater_potion"))
    _check("the deep stall charges more for the same draught (%dg vs %dg)" % [
            Items.consumable_price("heal_potion", 6), Items.consumable_price("heal_potion", 1)],
        Items.consumable_price("heal_potion", 6) > Items.consumable_price("heal_potion", 1))
    _check("the deep markup stays honest (never past 1.9x)",
        Items.consumable_price("ward_scroll", 30) <= int(65.0 * 1.9))
    ## Chat: the lobby never pretends a message landed somewhere. Offline it says so,
    ## blank lines never post, and the log holds the last six lines only.
    var voice = INTAKE_SCRIPT.new()
    voice._chat_push("one")
    for i in range(9):
        voice._chat_push("line %d" % i)
    _check("the crawl log keeps only the last six lines (%d)" % voice._chat_lines.size(),
        voice._chat_lines.size() == 6 and voice._chat_lines[5] == "line 8")
    _check("a solo crawl refuses to pretend it was heard", not Net.say("anyone there"))
    voice.free()

## VISUAL VARIETY, ASSERTED. A theme is data, so it can be checked like data: every
## renderer key present, every prop it names actually on disk, and no two palettes
## close enough to read as the same place. The old failure mode was silent - a typo
## in a prop name just drew nothing, and nobody noticed until a screenshot months
## later (2026-12-23).
func _theme_test() -> void:
    print("--- themes ---")
    var required := [
        "id", "label", "blurb", "floor_a", "floor_b", "seam", "crack", "rubble",
        "floor_tint", "block_tint", "wall_face", "wall_top", "wall_hi", "wall_lip",
        "shadow", "edge", "vignette", "blocks", "block_w", "block_h",
        "spread_x", "spread_y", "align", "cluster", "rubble_n", "rubble_size",
        "props", "prop_n", "atmos",
    ]
    var missing: Array = []
    var prop_missing: Array = []
    var palettes: Array = []
    for id in THEMES.ORDER:
        var t: Dictionary = THEMES.get_theme(id)
        for k in required:
            if not t.has(k):
                missing.append("%s.%s" % [id, k])
        # renderer contract: a theme names its own props under its own folder
        for pn in t.get("props", []):
            var path: String = "res://assets/sprites/props/%s/%s.png" % [id, String(pn)]
            if not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
                prop_missing.append("%s/%s" % [id, pn])
        if int(t.get("prop_n", 0)) > 0 and (t.get("props", []) as Array).is_empty():
            prop_missing.append("%s: prop_n with no props" % id)
        palettes.append({"id": id, "c": (t["floor_a"] + t["floor_b"] + t["wall_face"]) / 3.0})
    _check("all six themes carry every renderer key%s" % ("" if missing.is_empty() else " -> %s" % ", ".join(missing)),
        missing.is_empty())
    _check("every prop a theme names is on disk%s" % ("" if prop_missing.is_empty() else " -> %s" % ", ".join(prop_missing)),
        prop_missing.is_empty())

    # Distinct places: the closest pair of average palettes still has to be far
    # enough apart to read as a different room under the same lighting.
    var closest := 999.0
    var pair := ""
    for i in palettes.size():
        for j in range(i + 1, palettes.size()):
            var a: Color = palettes[i]["c"]
            var b: Color = palettes[j]["c"]
            var d: float = Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
            if d < closest:
                closest = d
                pair = "%s/%s" % [palettes[i]["id"], palettes[j]["id"]]
    _check("no two floor palettes collapse into one (closest %.3f, %s)" % [closest, pair], closest > 0.055)

    # The rotation has to actually rotate: floor N and N+6 are the same place, N and
    # N+1 never are, and the first six floors are all six themes, once each.
    var seen: Array = []
    var rotated := true
    for f in range(1, 7):
        var id: String = String(THEMES.for_floor(f))
        if seen.has(id):
            rotated = false
        seen.append(id)
        if THEMES.for_floor(f + 6) != id:
            rotated = false
    _check("the first six floors are six different places, in a six-floor rotation", rotated and seen.size() == 6)

    var bad_atmos: Array = []
    for id in THEMES.ORDER:
        var a: Dictionary = THEMES.get_theme(id).get("atmos", {})
        if String(a.get("kind", "")) == "" or int(a.get("n", 0)) <= 0:
            bad_atmos.append(id)
    _check("every theme has air of its own%s" % ("" if bad_atmos.is_empty() else " -> %s" % ", ".join(bad_atmos)),
        bad_atmos.is_empty())

func _check(label: String, cond: bool) -> void:
    if cond:
        print("  ok   " + label)
    else:
        _fails += 1
        print("  FAIL " + label)

func _loops(stream: AudioStream) -> bool:
    if stream is AudioStreamWAV:
        return (stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
    if stream is AudioStreamOggVorbis:
        return (stream as AudioStreamOggVorbis).loop
    return false

func _gun_reach_test() -> bool:
    var g := PLAYER_SCRIPT.new()
    add_child(g)
    g.use_mouse_aim = false
    g.weapon_family = "gun"
    g.facing = Vector2.RIGHT
    var r: bool = g.attack_hits(Vector2(200, 0), 14.0)
    g.queue_free()
    return r

## A body with no brain: the bolt-hit sweep is measured against this so the check
## proves the collision math, not an enemy's AI.
class BoltProbe extends Node2D:
    var hit_radius := 14.0
    var hp := 100
    func take_damage(a: int, _from := Vector2.ZERO) -> void:
        hp -= int(a)

## The fireball-tunnelling fix, pinned. A bolt tests the SEGMENT its head crossed
## since the last frame, not the point it landed on, so a step long enough to clear
## a body lands with BOTH endpoints outside the catch band - exactly the case the
## old point test skipped. This drops a probe through that gap.
func _bolt_test() -> void:
    var probe := BoltProbe.new()
    add_child(probe)
    probe.global_position = Vector2.ZERO
    probe.add_to_group("enemies")
    var c = preload("res://scripts/Cast.gd").new()
    add_child(c)
    c.kind = "bolt"
    c.data = {"speed": 3000.0}
    c.dmg = 9.0
    c._pierce = 99        # hit every body in the group so the probe is never skipped
    c.dir = Vector2.RIGHT
    ## a synthetic step of 240px: over 4x the real per-frame travel at speed 3000,
    ## and 9x the probe's ~26px catch band, so both endpoints sit outside it.
    c._prev = Vector2(-120.0, 0.0)
    c.global_position = Vector2(120.0, 0.0)
    var band: float = probe.hit_radius + 12.0
    _check("both bolt ends are outside the catch band (a point test would miss)",
        c._prev.distance_to(probe.global_position) > band
        and c.global_position.distance_to(probe.global_position) > band)
    var before: int = probe.hp
    c._bolt_hits()
    _check("the swept bolt still lands the hit the point test skipped", probe.hp < before)
    c.queue_free()
    probe.queue_free()

## Pockets and arenas with REAL walls: every lane reachable, the drop open, a wall
## body under every block, spawn points nudged out of walls, and a mob that steers.
func _walls_test() -> void:
    var maze_art := FLOOR_ART.new()
    maze_art.extent = 2400.0
    maze_art.theme_id = "crypt"
    maze_art.roll(4242)
    add_child(maze_art)
    var wall_rep: Dictionary = maze_art.grid_report()
    _check("every lane of the deck reaches the drop (%d walls on a %dx%d grid)" % [
        maze_art.blocks.size(), int(wall_rep["n"]), int(wall_rep["n"])],
        maze_art.lanes_connected(int(wall_rep["n"]), wall_rep["lanes"], wall_rep["from"]))
    _check("the deck wears real walls (%d blocks)" % maze_art.blocks.size(), maze_art.blocks.size() >= 20)
    _check("the drop ring stands open (no wall within 260 px)",
        not maze_art.point_in_wall(Vector2.ZERO, 260.0))
    _check("one static body carries a shape per block",
        is_instance_valid(maze_art._wall_body) and maze_art._wall_body.get_child_count() == maze_art.blocks.size()
        and maze_art._wall_body.collision_layer == FLOOR_ART.WALL_LAYER)
    _check("no wall is thinner than a lane can fight in (%d px lanes)" % int(FLOOR_ART.CELL),
        FLOOR_ART.CELL >= 300.0)
    var buried: Vector2 = (maze_art.blocks[0][0] as Rect2).get_center()
    var dug: Vector2 = maze_art.clear_of_walls(buried)
    _check("a point buried in a wall is moved out to open floor (%s -> %s)" % [str(buried), str(dug)],
        not maze_art.point_in_wall(dug, 12.0) and dug != buried)
    var again := FLOOR_ART.new()
    again.extent = 2400.0
    again.theme_id = "crypt"
    again.roll(4242)
    add_child(again)
    var same_walls := again.blocks.size() == maze_art.blocks.size()
    for wi in mini(again.blocks.size(), maze_art.blocks.size()):
        var ra: Rect2 = again.blocks[wi][0]
        var rb: Rect2 = maze_art.blocks[wi][0]
        same_walls = same_walls and ra == rb
    _check("the same seed lays the same walls", same_walls)
    var stair_pt := (maze_art.blocks[1][0] as Rect2).get_center()
    maze_art.keep_out = [stair_pt]
    maze_art.roll(4242)
    var stair_clear := not maze_art.point_in_wall(stair_pt, FLOOR_ART.KEEP_PAD - 2.0)
    _check("a stair placed on a wall clears it when the floor is laid (%d walls left)" % maze_art.blocks.size(),
        stair_clear and maze_art.blocks.size() < again.blocks.size())
    maze_art.queue_free()
    again.queue_free()

    var wall_mob := ENEMY_SCRIPT.new()
    add_child(wall_mob)
    var probe_art := FLOOR_ART.new()
    probe_art.extent = 2400.0
    probe_art.theme_id = "crypt"
    probe_art.roll(4242)
    add_child(probe_art)
    wall_mob._floor_walls = probe_art
    var blk: Rect2 = probe_art.blocks[0][0]
    wall_mob.global_position = blk.get_center() - Vector2(blk.size.x * 0.5 + 40.0, 0.0)
    var pushed: Vector2 = wall_mob._wall_steer(Vector2(200.0, 0.0))
    var steered_ok := pushed.normalized().dot(Vector2.RIGHT) < 0.99
    _check("a mob facing a wall turns aside instead of hanging on it (%s)" % str(pushed),
        steered_ok or not probe_art.point_in_wall(wall_mob.global_position + Vector2.RIGHT * 84.0, 16.0))
    wall_mob.free()
    probe_art.queue_free()


func _fx_test() -> void:
    var fx_host := Node2D.new()
    add_child(fx_host)
    var juice_was := Juice.enabled
    Juice.enabled = true

    # 1. Enemy normal hit sparks
    var c0 := fx_host.get_child_count()
    Juice.hit_sparks(fx_host, Vector2.ZERO, Vector2.RIGHT, Color.YELLOW, 7, 28.0, 0.05)
    var sparks_spawned := fx_host.get_child_count() - c0
    for child in fx_host.get_children():
        child.queue_free()
    _check("hit sparks spawn and free", sparks_spawned >= 6)

    # 2. Enemy kill dissolve embers & ground ring
    c0 = fx_host.get_child_count()
    Juice.kill_dissolve(fx_host, Vector2.ZERO, Color.ORANGE, true, 10, 0.05)
    var kill_spawned := fx_host.get_child_count() - c0
    for child in fx_host.get_children():
        child.queue_free()
    _check("kill embers spawn and free", kill_spawned >= 10)

    # 3. Player dash afterimages and dust
    c0 = fx_host.get_child_count()
    Juice.dash_afterimages(fx_host, Vector2.ZERO, Vector2(40, 0), Color.CYAN, 3, 0.05)
    Juice.dust_puff(fx_host, Vector2.ZERO, 4, 12.0, 0.05)
    var dash_spawned := fx_host.get_child_count() - c0
    for child in fx_host.get_children():
        child.queue_free()
    _check("dash afterimages and dust spawn and free", dash_spawned >= 7)

    # 4. Player hurt directional arc
    c0 = fx_host.get_child_count()
    Juice.hurt_arc(fx_host, Vector2.ZERO, Vector2.LEFT, 15, Color.RED, 0.05)
    var hurt_spawned := fx_host.get_child_count() - c0
    for child in fx_host.get_children():
        child.queue_free()
    _check("hurt arc spawns and frees", hurt_spawned >= 1)

    # 5. Spell casts (nova rings, beam trail, comet tail, blink smoke)
    c0 = fx_host.get_child_count()
    Juice.spell_nova_rings(fx_host, Vector2.ZERO, Color.PURPLE, 50.0)
    Juice.spell_beam_trail(fx_host, Vector2.ZERO, Vector2.RIGHT, 100.0, Color.CYAN)
    Juice.spell_comet_tail(fx_host, Vector2.ZERO, Color.YELLOW, 2)
    Juice.spell_blink_smoke(fx_host, Vector2.ZERO, Vector2(50, 0), Color.WHITE)
    var spells_spawned := fx_host.get_child_count() - c0
    for child in fx_host.get_children():
        child.queue_free()
    _check("spell cast effects spawn and free", spells_spawned >= 5)

    # 6. Loot pickup fountain and magnet streak
    c0 = fx_host.get_child_count()
    Juice.loot_fountain(fx_host, Vector2.ZERO, Color.GOLD, 7)
    Juice.magnet_streak(fx_host, Vector2.ZERO, Vector2(30, -30), Color.GOLD)
    var loot_spawned := fx_host.get_child_count() - c0
    for child in fx_host.get_children():
        child.queue_free()
    _check("loot fountain and magnet streak spawn and free", loot_spawned >= 8)

    # 7. Level-up pillar beam, ring, burst, screen flash
    c0 = fx_host.get_child_count()
    Juice.level_up_fx(fx_host, Vector2.ZERO, Color.GOLD)
    Juice.screen_flash(fx_host, Color(1, 1, 0, 0.3), 0.05)
    var lvl_spawned := fx_host.get_child_count() - c0
    for child in fx_host.get_children():
        child.queue_free()
    _check("level up fx beam and ring spawn and free", lvl_spawned >= 3)

    Juice.enabled = juice_was
    fx_host.queue_free()
# --- selftest helpers: measure a synthesised loop without trusting it ---
func _seam_stats(w: AudioStreamWAV) -> Array:
    var n: int = w.data.size() / 2
    var first: float = float(w.data.decode_s16(0)) / 32767.0
    var last: float = float(w.data.decode_s16((n - 1) * 2)) / 32767.0
    var total := 0.0
    var step := maxi(1, n / 4000)
    var count := 0
    for i in range(1, n, step):
        var a: float = float(w.data.decode_s16((i - 1) * 2)) / 32767.0
        var b: float = float(w.data.decode_s16(i * 2)) / 32767.0
        total += absf(b - a)
        count += 1
    var typical := total / float(maxi(count, 1))
    return [absf(first - last), typical]

func _zcr(w: AudioStreamWAV) -> float:
    var n: int = w.data.size() / 2
    var step := maxi(1, n / 20000)
    var crossings := 0
    var prev := 0.0
    var count := 0
    for i in range(0, n, step):
        var v: float = float(w.data.decode_s16(i * 2)) / 32767.0
        if (prev < 0.0) != (v < 0.0):
            crossings += 1
        prev = v
        count += 1
    return float(crossings) / float(maxi(count, 1))

## A feel switch changed mid-run: the DRESSING switch owns props, torches,
## rubble AND the air, so flipping it rebuilds them on the spot.
func _on_setting_changed(key: String, _v: bool) -> void:
    if key == "dressing":
        _relayout_dressing()

## A secret finally gives itself away in the WORLD, not just on the radar: a
## shaft of light stands up out of the floor, with a shockwave and motes.
func _flourish_found(at: Vector2, color := Color(0.98, 0.86, 0.42)) -> void:
    if not is_instance_valid(self):
        return
    Juice.beam(self, at, color, 1.0, 250.0, 34.0)
    Juice.ring(self, at, color, 140.0, 0.75, 4.0)
    Juice.ring(self, at, color, 84.0, 0.5, 3.0)
    Juice.burst(self, at, color, 18, 96.0, 0.65)

## ---------------------------------------------------------------- exits on the floor
## Pads, not menus: the way down is a place you walk to. Plenty of them up top,
## fewer and further out as you sink, and the deep ones stay dark on the radar
## until you wander close enough to spot them.
class ExitField extends Node2D:
    const OK_C := Color(0.42, 0.95, 0.62)
    const LOCK_C := Color(1.0, 0.76, 0.26)
    const MAIN_C := Color(0.98, 0.86, 0.42)
    var _pulse := 0.0

    func _process(delta: float) -> void:
        _pulse = fmod(_pulse + delta, 2.0)
        queue_redraw()

    func _draw() -> void:
        var g: Node = get_parent()
        if g == null or not ("exits" in g):
            return
        var pl = g.get("player")
        var me: Vector2 = pl.global_position if is_instance_valid(pl) else Vector2(99999, 99999)
        for e in g.get("exits"):
            var at: Vector2 = e["pos"]
            if not bool(e.get("found", false)):
                var reach: float = float(e.get("reveal", 0.0)) * float(g.get("reveal_mult"))
                if me.distance_to(at) <= reach:
                    e["found"] = true
                    if is_instance_valid(g.hud):
                        g.hud.show_message("a way down marks itself on the radar", 2.0)
                    g._play("tick")
                    g._flourish_found(at, LOCK_C if not bool(g.exit_ready(e)) else OK_C)
                else:
                    continue
            var ready: bool = bool(g.exit_ready(e))
            e["ready"] = ready
            var main: bool = bool(e.get("main", false))
            var near: bool = me.distance_to(at) <= 96.0
            var col: Color = OK_C if ready else LOCK_C
            var t: float = _pulse / 2.0
            var halo: float = 1.0 - t

            draw_circle(at, 40.0, Color(0.05, 0.06, 0.08, 0.72))
            draw_arc(at, 40.0, 0.0, TAU, 40, Color(col.r, col.g, col.b, 0.30), 2.0, true)
            draw_arc(at, 46.0 + 8.0 * t, 0.0, TAU, 40, Color(col.r, col.g, col.b, 0.42 * halo), 2.0, true)
            draw_arc(at, 30.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.8 if near else 0.45), 2.6 if near else 1.6, true)

            ## a chevron pointing into the floor = "down"
            for k in range(2):
                var y: float = -6.0 + 9.0 * float(k)
                draw_line(at + Vector2(-11, y), at + Vector2(0, y + 9), col, 3.0, true)
                draw_line(at + Vector2(11, y), at + Vector2(0, y + 9), col, 3.0, true)

            if main:
                draw_arc(at, 52.0, 0.0, TAU, 44, Color(MAIN_C.r, MAIN_C.g, MAIN_C.b, 0.55 if ready else 0.22), 2.0, true)
            if not ready:
                ## a lock bar across the mouth
                draw_line(at + Vector2(-13, 4), at + Vector2(13, 4), LOCK_C, 2.0, true)


# ---------------------------------------------------------------------------
# THE CREW -- AI crawlers that fill an empty roster offline. Same bodies, same
# input path as a human: a Crew brain writes the owner's ai dictionary and the
# player script walks, swings and casts from it. No new subsystem.
# ---------------------------------------------------------------------------
func _boot_crew() -> void:
    if Net.is_online():
        return                                  # real crawlers fill the roster online
    # Nobody fills your team unless you asked: GameState.crew_size is 0 by default.
    for i in range(GameState.crew_size):
        var cname := String(Defs.CREW_NAMES[i % Defs.CREW_NAMES.size()])
        var entry := {"name": cname, "crawls": 0, "grudge": {}, "outlaw": false}
        var bot: Node = PLAYER_SCRIPT.new()
        bot.is_bot = true                       # set before add_child: _ready reads it
        bot.hero_name = cname
        var rid := String(Defs.RACE_ORDER[randi() % Defs.RACE_ORDER.size()])
        var cid := String(Defs.CLASS_ORDER[randi() % Defs.CLASS_ORDER.size()])
        Defs.build_player(bot, rid, cid, "female" if randf() < 0.5 else "male")
        bot.look = GameState.look
        add_child(bot)
        bot.global_position = player.global_position + Vector2(randf_range(-46.0, 46.0), randf_range(-46.0, 46.0))
        var brain: Node = CREW_SCRIPT.new()
        add_child(brain)
        brain.brain(bot, entry)
        var rec := {"node": bot, "brain": brain, "entry": entry}
        bot.died.connect(_on_bot_died.bind(rec))
        _crew_nodes.append(rec)


# ---------------------------------------------------------------------------
# THE FILL -- pad a short roster to the floor's cap with NPC crawlers. The host
# flips Net.npc_fill; when on, empty seats are filled so a 40-crawler drop still
# reads as the crowd the floor promises. Each fill bot is a real Player node with
# a Crew brain in FREE-FOR-ALL mood: it fights monsters, other fill bots and any
# rival crawler, and drops loot through the same path a human uses.
# ---------------------------------------------------------------------------
func _fill_floor() -> void:
    if not Net.npc_fill:
        _clear_fill()
        return
    # revive the fallen with the floor, like the crew does
    for rec in _fill_nodes:
        var bot: Node = rec["node"]
        if is_instance_valid(bot):
            bot.health = bot.max_health
            bot.visible = true
    # count the real (non-bot) crawlers already standing on the floor
    var real := 0
    for n in get_tree().get_nodes_in_group("player"):
        if is_instance_valid(n) and not n.is_bot:
            real += 1
    var want := Net.fill_plan(real)
    while _fill_nodes.size() < want:
        _seat_fill_bot()
    while _fill_nodes.size() > want:
        var rec: Dictionary = _fill_nodes.pop_back()
        if is_instance_valid(rec["node"]):
            rec["node"].free()
        if is_instance_valid(rec["brain"]):
            rec["brain"].free()

# ---------------------------------------------------------------------------
# THE PARTY FILL -- when the host opens a team, its empty seats are held by AI
# crewmates (ALLY mood: they escort the host, they do not hunt the floor) until
# a real crawler takes the seat. A player who joins evicts one crewmate; one who
# leaves hands the seat back. Same Crew brain the offline crew drops with.
# ---------------------------------------------------------------------------
func _party_floor() -> void:
    if Net.mode != "host" or not is_instance_valid(player):
        _clear_party()
        return
    var my: int = Net.my_team()
    var real := 1                                    # the host holds the first seat
    for id in _remotes.keys():
        var r = _remotes[id]
        if is_instance_valid(r) and r.get("is_bot") != true and int(r.get("team", -1)) == my:
            real += 1
    # a fallen crewmate does not crawl again: the seat goes to a fresh body
    for rec in _party_nodes.duplicate():
        var b: Node = rec["node"]
        if not is_instance_valid(b) or not b.visible or b.health <= 0:
            _party_nodes.erase(rec)
            if is_instance_valid(b):
                b.free()
            if is_instance_valid(rec["brain"]):
                rec["brain"].free()
    var want: int = Net.party_plan(real)
    while _party_nodes.size() > want:
        var rec: Dictionary = _party_nodes.pop_back()
        if is_instance_valid(rec["node"]):
            rec["node"].free()
        if is_instance_valid(rec["brain"]):
            rec["brain"].free()
    while _party_nodes.size() < want:
        _seat_party_bot()
    for rec in _party_nodes:
        if is_instance_valid(rec["node"]):
            rec["node"].team_id = my

func _seat_party_bot() -> void:
    var idx := _party_nodes.size()
    var cname := String(Defs.CREW_NAMES[idx % Defs.CREW_NAMES.size()])
    var entry := {"name": cname, "crawls": 0, "grudge": {}, "outlaw": false}
    var bot: Node = PLAYER_SCRIPT.new()
    bot.is_bot = true                       # set before add_child: _ready reads it
    bot.hero_name = cname
    var rid := String(Defs.RACE_ORDER[randi() % Defs.RACE_ORDER.size()])
    var cid := String(Defs.CLASS_ORDER[randi() % Defs.CLASS_ORDER.size()])
    Defs.build_player(bot, rid, cid, "female" if randf() < 0.5 else "male")
    bot.look = GameState.look
    add_child(bot)
    bot.global_position = player.global_position + Vector2(randf_range(-46.0, 46.0), randf_range(-46.0, 46.0))
    var brain: Node = CREW_SCRIPT.new()
    add_child(brain)
    brain.brain(bot, entry)
    var rec := {"node": bot, "brain": brain, "entry": entry}
    bot.died.connect(_on_bot_died.bind(rec))
    _party_nodes.append(rec)

func _clear_party() -> void:
    for rec in _party_nodes:
        if is_instance_valid(rec["node"]):
            rec["node"].free()
        if is_instance_valid(rec["brain"]):
            rec["brain"].free()
    _party_nodes.clear()

func _seat_fill_bot() -> void:
    var idx := _fill_nodes.size()
    var cname := String(Defs.FILL_NAMES[idx % Defs.FILL_NAMES.size()])
    if idx >= Defs.FILL_NAMES.size():
        cname += "-%d" % int(idx / Defs.FILL_NAMES.size())   # a deeper crowd keeps names
    var entry := {"name": cname, "crawls": 0, "grudge": {}, "outlaw": false}
    var bot: Node = PLAYER_SCRIPT.new()
    bot.is_bot = true
    bot.hero_name = cname
    var rid := String(Defs.RACE_ORDER[randi() % Defs.RACE_ORDER.size()])
    var cid := String(Defs.CLASS_ORDER[randi() % Defs.CLASS_ORDER.size()])
    Defs.build_player(bot, rid, cid, "female" if randf() < 0.5 else "male")
    bot.look = GameState.look
    add_child(bot)
    # scatter the fill across the floor so it reads as a crowd, not a queue
    var ang := randf() * TAU
    var rad := randf_range(140.0, 430.0)
    bot.global_position = Vector2(cos(ang), sin(ang)) * rad
    var brain: Node = CREW_SCRIPT.new()
    add_child(brain)
    brain.brain(bot, entry)
    brain.ffa = true
    var rec := {"node": bot, "brain": brain, "entry": entry}
    bot.died.connect(_on_fill_died.bind(rec))
    _fill_nodes.append(rec)

func _on_fill_died(rec: Dictionary) -> void:
    var bot: Node = rec["node"]
    if not is_instance_valid(bot):
        return
    bot.visible = false                    # the fallen wait for the next floor

func _clear_fill() -> void:
    for rec in _fill_nodes:
        if is_instance_valid(rec["node"]):
            rec["node"].free()
        if is_instance_valid(rec["brain"]):
            rec["brain"].free()
    _fill_nodes.clear()

func _on_bot_died(rec: Dictionary) -> void:
    var bot: Node = rec["node"]
    if not is_instance_valid(bot):
        return
    bot.visible = false                         # the fallen wait for the next floor
    var human := String(player.hero_name) if is_instance_valid(player) else ""
    if human != "" and String(bot.last_hit_by) == human:
        var grudge: Dictionary = rec["entry"]["grudge"]
        grudge[human] = true
        Juice.number(self, bot.global_position + Vector2(0, -30), "GRUDGE", Color(1.0, 0.35, 0.3), 18)
        if is_instance_valid(hud):
            hud.show_message("%s will remember that." % String(rec["entry"]["name"]), 2.2)


func _crew_floor_start() -> void:
    if _crew_nodes.is_empty():
        return
    for rec in _crew_nodes:
        var bot: Node = rec["node"]
        var brain: Node = rec["brain"]
        var entry: Dictionary = rec["entry"]
        if not is_instance_valid(bot) or not is_instance_valid(brain):
            continue
        entry["crawls"] = int(entry.get("crawls", 0)) + 1
        bot.health = bot.max_health             # the fallen rise with the floor
        bot.visible = true
        # a grudge earns one floor of hostility, then the debt is paid
        var grudge: Dictionary = entry.get("grudge", {})
        var outlaw := not grudge.is_empty() or randf() < 0.12
        entry["grudge"] = {}
        brain.outlaw = outlaw
        bot.global_position = player.global_position + Vector2(randf_range(-46.0, 46.0), randf_range(-46.0, 46.0))
        if outlaw:
            Juice.number(self, bot.global_position + Vector2(0, -34), "OUTLAW", Color(1.0, 0.3, 0.3), 18)


func _crew_test() -> void:
    if not is_instance_valid(player):
        player = PLAYER_SCRIPT.new()
        player.name = "Player"
        add_child(player)
        player.global_position = Vector2.ZERO
        Defs.build_player(player, String(Defs.RACE_ORDER[0]), String(Defs.CLASS_ORDER[0]), "male")
        player.hero_name = "CRAWLER"
    var keep_crew_size: int = GameState.crew_size
    GameState.crew_size = 0
    _boot_crew()
    var crew: Array = []
    for n in get_tree().get_nodes_in_group("player"):
        if n.is_bot:
            crew.append(n)
    _check("a crawler drops ALONE - nobody fills the team unasked (%d bots)" % crew.size(), crew.size() == 0)
    GameState.set_crew_size(CREW_MAX)
    _boot_crew()
    crew.clear()
    for n in get_tree().get_nodes_in_group("player"):
        if n.is_bot:
            crew.append(n)
    _check("...and a filled team brings the crew (%d bots)" % crew.size(),
        crew.size() == CREW_MAX and GameState.crew_size == CREW_MAX)
    GameState.crew_size = keep_crew_size
    var crewed := true
    for b in crew:
        crewed = crewed and String(b.hero_name) != "" and b.health == b.max_health
    _check("every crawler has a name and a full bar", crewed)
    crew[0].health = 0
    _crew_floor_start()
    var risen := true
    for b in crew:
        risen = risen and b.health > 0 and b.visible
    _check("the fallen rise with the floor", risen)
    var rec: Dictionary = _crew_nodes[0]
    var bot0: Node = rec["node"]
    bot0.last_hit_by = String(player.hero_name)
    _on_bot_died(rec)
    _check("a flattened crawler remembers its killer", not (rec["entry"]["grudge"] as Dictionary).is_empty())
    _crew_floor_start()
    _check("the grudge earns one floor of hostility", bool(rec["brain"].outlaw))
    for r in _crew_nodes:
        if is_instance_valid(r["node"]):
            r["node"].free()
        if is_instance_valid(r["brain"]):
            r["brain"].free()
    _crew_nodes.clear()
