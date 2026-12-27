#===============================================================================
# Overworld settings: character animation, terrain actions and Ride Pokémon.
# (The spawning of wild Pokémon on the map is in 002_OverworldSpawnSettings.rb.)
#===============================================================================
module Settings
  #-----------------------------------------------------------------------------
  # Character animation
  #
  #   1. Walking charsets with 8 frames per direction (instead of 4), for the
  #      player and for every event/NPC.
  #   2. An optional separate "stand" sheet, drawn whenever a character is at
  #      rest, so the walking sheet does not need to contain a standing pose.
  #   3. An idle animation for the player, which starts after standing still for
  #      CHARSET_IDLE_DELAY seconds and stops the moment the player does anything.
  #-----------------------------------------------------------------------------
  # Frames (columns) per direction in an extended walking sheet. Frames 0-7 loop
  # in order while walking. Without a separate stand sheet (see
  # CHARSET_STAND_SUFFIX), frame 0 doubles as the standing pose.
  CHARSET_WALK_FRAMES   = 8
  # Frames per direction in stock Essentials sheets. Any sheet that is not
  # detected as extended is treated as this, so old graphics keep working.
  CHARSET_LEGACY_FRAMES = 4

  # A sheet always has 4 rows (down, left, right, up). A 4-column sheet of
  # normal characters is taller than wide, and an 8-column sheet is wider than
  # tall, so the sheet's width/height ratio tells them apart. Sheets at or above
  # this ratio are treated as CHARSET_WALK_FRAMES. Set CHARSET_AUTO_DETECT to
  # false to treat every sheet as CHARSET_LEGACY_FRAMES unless listed in
  # CHARSET_FRAME_OVERRIDES.
  CHARSET_AUTO_DETECT           = true
  CHARSET_AUTO_DETECT_MIN_RATIO = 1.0

  # Per-file exceptions to auto-detection, for sheets whose single frame is
  # wider than it is tall (so they would be misread as 8 frames), or any sheet
  # that needs a specific frame count. Key = graphic filename without extension.
  #   "boulder_wide" => 4,
  #   "dragon_walk"  => 8,
  CHARSET_FRAME_OVERRIDES = {
  }

  # Frame count by folder, for graphics that don't follow the ratio rule. The
  # Pokémon sheets of the overworld spawner (Graphics/Characters/Followers/) are
  # usually square, which auto-detection would take for 8 frames. Checked after
  # CHARSET_FRAME_OVERRIDES and before auto-detection; the key is the start of the
  # graphic's name (as written in the event, case ignored).
  CHARSET_FOLDER_FRAMES = {
    "Followers/"       => 4,
    "Followers shiny/" => 4
  }

  # If a walking sheet "boy_walk" has a matching "boy_walk" + this suffix, that
  # sheet is shown whenever the character is standing still, and the walking
  # sheet is used only while walking. Without one, the walking sheet's frame
  # (original pattern) is used for standing, as in stock Essentials.
  CHARSET_STAND_ENABLED = true
  CHARSET_STAND_SUFFIX  = "_stand"

  # Idle animation (player only).
  CHARSET_IDLE_ENABLED = true
  # Seconds the player must stand still before the idle animation begins.
  CHARSET_IDLE_DELAY       = 10.0
  # Seconds each idle frame is shown for.
  CHARSET_IDLE_FRAME_TIME  = 0.15
  # The idle sheet for a walking sheet "boy_walk" is "boy_walk" + this suffix.
  CHARSET_IDLE_SUFFIX      = "_idle"
  # If more than this many seconds pass between two map updates, the player was
  # in a menu, battle or another scene, so the idle timer starts over.
  CHARSET_IDLE_RESET_GAP   = 0.5
  # Whether pressing the Use/Back/Action buttons or a direction (even when
  # blocked) also restarts the idle timer. If false, only real movement,
  # turning, events and menus do.
  CHARSET_IDLE_RESET_ON_INPUT = true

  #-----------------------------------------------------------------------------
  # Terrain: deep terrain, ice slides, ledge hops and spinning
  #-----------------------------------------------------------------------------
  # Deep terrain, keyed by terrain tag id: the player sinks and moves slower.
  # Terrain tags that are not listed here are left alone. Options for each:
  #   :deep     => true for deep terrain.
  #   :sink     => pixels the character sinks (16 = half a tile).
  #   :speed    => speed multiplier while moving in it (1.0 = normal).
  DEEP_TERRAIN = {
    :DeepSand => { :deep => true, :sink => 16, :speed => 0.6 },
    :DeepSnow => { :deep => true, :sink => 16, :speed => 0.5 },
    :Marsh    => { :deep => true, :sink => 16, :speed => 0.45 }
  }

  # Poses a character can be in (Game_Player#terrain_pose) and the sheet each
  # one shows: "<walking sheet name>_slide" while sliding on ice, "_hop" while
  # jumping a ledge, "_spin" while spinning. The sheet must be the same height as
  # the charset in use, with frames of the same width and any number of columns.
  # Without such a sheet nothing changes.
  TERRAIN_POSE_SUFFIXES = { :hop => "_hop", :slide => "_slide", :spin => "_spin" }

  # Seconds each frame of the slide animation is shown.
  SLIDE_FRAME_TIME = 0.08
  SLIDE_ENABLED    = true
  HOP_ENABLED      = true

  # Spinning on the spot (hold the Spin Right/Left button in the field).
  SPIN_ENABLED        = true
  # Seconds between each quarter turn.
  SPIN_STEP_TIME      = 0.14
  # Used when the Back (run) button was held as the spin button was pressed.
  SPIN_FAST_STEP_TIME = 0.07
  # Default keys, changeable in Options > Controls: [keyboard key, gamepad
  # button or trigger]. Q / E and the gamepad's left / right trigger.
  SPIN_CW_DEFAULT  = [:E, :RIGHTTRIGGER]
  SPIN_CCW_DEFAULT = [:Q, :LEFTTRIGGER]

  #-----------------------------------------------------------------------------
  # Ride Pokémon
  #
  #   1. Riding: like the bike, but on a Pokémon from the party. Travel speed
  #      depends on the species/form of the Pokémon being ridden.
  #   2. Surf and dive speeds that depend on the Pokémon that used Surf/Dive.
  #   3. Soaring: a ridden Pokémon that can soar lifts the player 2 tiles into
  #      the air. The player flies over most terrain (even impassable terrain),
  #      but only after a game switch has been turned on.
  #-----------------------------------------------------------------------------
  # Key item that lets the player get on/off a Pokémon (see "Ride Gear" in
  # Ride_Pokemon_items.txt). It is not used from the Bag: while the player has it
  # in the Bag, RIDE_BUTTON gets on and off. RIDE_ITEM = nil (or
  # RIDE_REQUIRE_ITEM = false) lets the button work without the item.
  RIDE_ITEM         = :RIDEGEAR
  RIDE_REQUIRE_ITEM = true

  # Button that gets on/off a Pokémon: asks which Pokémon to ride (or, while
  # surfing, which Pokémon that can soar to take off with). Input::QUICK_DOWN is
  # the S key by default (also Page Down / right shoulder button); it normally
  # opens the Ready Menu, which it still does whenever there is nothing to ride
  # or the item is missing. nil = no button; another button: e.g. :JUMPUP (use pbRideMenu from events).
  RIDE_BUTTON = :QUICK_DOWN   # the name of an Input constant (Input isn't loaded yet here)

  # How the Pokémon to ride is chosen:
  #   :list   a list like the Ready Menu's (the HM Pokémon), with only the
  #           Pokémon that can be ridden (or can soar, when taking off from water)
  #   :party  the party screen
  RIDE_CHOOSER = :list

  # Game switch that must be ON before the player can soar. nil = no switch.
  SOAR_SWITCH = 90

  # Button that takes off / lands while riding a Pokémon that can soar.
  # Input::QUICK_UP is the A key by default (also Page Up / left shoulder
  # button); it normally opens the Ready Menu, which it still does whenever
  # soaring isn't possible. Note that the X key is Back.
  SOAR_BUTTON = :QUICK_UP   # the name of an Input constant

  # Height of the player above the ground while soaring, in pixels (2 tiles of
  # 32 px).
  SOAR_HEIGHT = 2 * 32
  # Seconds taken to rise/descend.
  SOAR_RISE_TIME = 0.6

  # Seconds after the player stops moving in the air, or on/under the water,
  # before the idle animation starts (the "<sheet>_idle" sheet). nil = no quick
  # idle (surfing and diving then use CHARSET_IDLE_DELAY).
  SOAR_IDLE_DELAY = 0.1
  SURF_IDLE_DELAY = 3.0
  DIVE_IDLE_DELAY = 3.0

  # Ground shadow shown beneath the player while soaring.
  SOAR_SHADOW_WIDTH   = 28
  SOAR_SHADOW_HEIGHT  = 10
  SOAR_SHADOW_OPACITY = 120

  # Same rule as the bike: allowed on maps where the bike is (outdoor maps and
  # maps marked "Bicycle"). Maps can also opt out with the map flag "NoRide".
  RIDE_FOLLOWS_BIKE_RULES = true
  # Tall grass etc. (terrain with "must walk") can't be entered while riding,
  # like the bike.
  RIDE_BLOCKED_BY_MUST_WALK = true

  # Soaring is only allowed on outdoor maps (the map's "Outdoor" setting). Maps
  # with any of these flags never allow it, even if they are outdoors.
  SOAR_MAP_FLAGS_DENY = ["NoSoar", "Indoors"]
  RIDE_MAP_FLAG_DENY  = "NoRide"

  # Landing on water while soaring is possible if a Pokémon in the party knows
  # Surf (the badge is needed too). The player then starts surfing with that
  # Pokémon's :surf speed.
  SOAR_LAND_ON_WATER = true

  # While riding on the ground, walking into water starts surfing by itself if a
  # Pokémon in the party knows Surf. RIDE_AUTO_SURF_CONFIRM = true asks "Would
  # you like to use Surf?" first, as stock does.
  RIDE_AUTO_SURF         = true
  RIDE_AUTO_SURF_CONFIRM = false
  # Terrain tags the player can't fly over (the stock tag NoSoar, number 63).
  NO_SOAR_TERRAINS = [:NoSoar]

  # Moves that can't be used from the party while soaring.
  BLOCKED_WHILE_SOARING = [:SURF, :DIVE, :WATERFALL, :CUT, :ROCKSMASH,
                           :STRENGTH, :FLASH, :SWEETSCENT, :DEFOG, :ROCKCLIMB, :WHIRLPOOL]

  # Speeds are multipliers of walking speed (1.0 = one tile per 0.25 s).
  #   walking 1.0, running 2.0 (also stock surfing), stock bicycle 2.5
  RIDE_BASE_MOVE_TIME = 0.25
  RIDE_MIN_SPEED = 0.5
  RIDE_MAX_SPEED = 5.0

  # Per-Pokémon data. Look-up order for a Pokémon: its form id (:PONYTA_1),
  # then [:PONYTA, form], then the species (:PONYTA).
  #   :ride => speed while riding. Without it the Pokémon can't be ridden.
  #   :soar => speed while soaring. Without it the Pokémon can't soar (it must
  #            also have :ride).
  #   :surf => speed while surfing, when this Pokémon used Surf.
  #   :dive => speed while diving, when this Pokémon used Dive.
  #   :abilities => things the ridden Pokémon does by itself, without a menu or
  #            text:
  #       :cut           cuts trees ("CutTree" events) it runs into
  #       :rock_smash    smashes rocks ("SmashRock" events) it runs into
  #       :strength      pushes boulders ("StrengthBoulder" events)
  #       :sludge        washes away "sludge_pile" events it runs into
  #       :flash         lights up dark maps ("DarkMap")
  #       :deep_terrain  isn't slowed by deep terrain (it still sinks)
  #       :defog         clears fog on maps with the "Defog" map flag
  #       :rock_climb    climbs :RockClimb terrain (rock walls)
  #       :waterfall     (while surfing) climbs waterfalls
  #       :whirlpool     (while surfing) dispels "Whirlpool" events
  #       :none          cosmetic only: the Pokémon is shown under the player,
  #                      who still walks, runs and spins as normal (no :ride
  #                      speed needed). Gets off by itself when the player
  #                      mounts the bike, surfs, dives and so on.
  # :waterfall and :whirlpool are read from the Pokémon that used Surf (the
  # ridden Pokémon is not riding while surfing); all the others from the ridden
  # Pokémon.
  # Entries are examples; replace them with your own.
  RIDE_DATA = {
    :PONYTA      => { :ride => 1.8 },
    :RAPIDASH    => { :ride => 2.4 },
    :PONYTA_1    => { :ride => 2.0 },                       # Galarian form
    :ARCANINE    => { :ride => 2.5 },
    :PIDGEOT     => { :ride => 2.2, :soar => 3.4 },
    :CHARIZARD   => { :ride => 2.0, :soar => 3.6 },
    :DRAGONITE   => { :ride => 2.0, :soar => 3.8, :surf => 2.4 },
    :GYARADOS    => { :surf => 3.2 },
    :WAILMER     => { :surf => 2.6 },
    :WAILORD     => { :surf => 3.0, :dive => 2.0 },
    :MANTINE     => { :surf => 3.2, :dive => 2.4 },
    :SKARMORY    => { :ride => 2.2, :soar => 3.2 },
    # Ride abilities
    :TAUROS      => { :ride => 2.4, :abilities => [:rock_smash] },
    :MACHAMP     => { :ride => 1.3, :abilities => [:strength] },
    :AMPHAROS    => { :ride => 1.5, :abilities => [:flash] },
    :MUDSDALE    => { :ride => 1.9, :abilities => [:deep_terrain, :strength] },
    :SCYTHER     => { :ride => 2.0, :abilities => [:cut] },
    :SWAMPERT    => { :ride => 1.6, :surf => 2.6, :abilities => [:sludge] },
    :BUTTERFREE  => { :ride => 1.8, :abilities => [:defog] },
    :RHYDON      => { :ride => 1.7, :abilities => [:rock_climb] },
    :LAPRAS      => { :ride => 1.4, :surf => 3.0, :dive => 1.8, :abilities => [:waterfall, :whirlpool] },
    :SNORLAX     => { :abilities => [:none] }
  }

  # Abilities that are read from the Pokémon that used Surf, and only count
  # while surfing.
  RIDE_SURF_ABILITIES = [:waterfall, :whirlpool]
  # Events a ridden Pokémon deals with by running into them: [name pattern,
  # ability]. (Sludge piles and whirlpools have their own names, below.)
  RIDE_ABILITY_EVENTS = [
    [/cuttree/i,   :cut],
    [/smashrock/i, :rock_smash]
  ]

  # Standing on land and facing an event named "sludge_pile", a Pokémon in the
  # party that knows Surf can wash it away (the badge for Surf is needed, as for
  # Surf itself).
  SLUDGE_EVENT_NAME = /sludge_pile/i
  # Sound played when it is washed away (a file of Audio/SE); nil for none.
  SLUDGE_SE = "Cut"

  # Whirlpools: events named "Whirlpool", placed on water. A Pokémon in the party
  # that knows Whirlpool (or a surfing Pokémon with the :whirlpool ability)
  # dispels it.
  WHIRLPOOL_EVENT_NAME = /whirlpool/i
  WHIRLPOOL_SE = "Cut"
  BADGE_FOR_WHIRLPOOL = -1

  # Rock Climb: terrain tag :RockClimb (id number 54) marks climbable rock. A
  # ridden Pokémon with :rock_climb walks onto it and over it in any direction;
  # stepping off onto ground ends the climb. Without the ability, a Pokémon in
  # the party that knows Rock Climb does it from the action button.
  BADGE_FOR_ROCK_CLIMB = -1

  # Defog (field move): clears fog from a map that has this map flag, both the
  # fog layer of the tileset and Fog weather. Cleared until you leave the map.
  DEFOG_MAP_FLAG = "Defog"
  # Badge needed (a BADGE_FOR_... style number), -1 for none.
  BADGE_FOR_DEFOG = -1
  # Seconds the fog takes to fade away.
  DEFOG_FADE_TIME = 2.0

  # Seconds the circle of light grows/shrinks when a ridden Pokémon's Flash
  # turns on or off.
  RIDE_FLASH_TIME = 0.7

  #-----------------------------------------------------------------------------
  # Unreal time
  #-----------------------------------------------------------------------------
  # true: the in-game clock (pbGetTimeNow: day/night tint, time-of-day
  # encounters, berries, phone calls...) runs on its own, faster than real time.
  # false: it follows the real clock.
  UNREAL_TIME = true
  # 50 = one real second is 50 game seconds (72 real minutes per game day). 60 =
  # a minute per second.
  UNREAL_TIME_PROPORTION = 50
  # Where the clock starts: [year, month, day, hour, minute].
  UNREAL_TIME_START = [1996, 4, 1, 12, 0]
  # How often (real seconds) the map's day/night tint is recalculated.
  UNREAL_TIME_TONE_INTERVAL = 5.0
  # Time also passes in battle (during the turns and command selection), and in
  # dialogue and the pause menu on the map. (Not in the Party and Bag screens.)
  UNREAL_TIME_IN_BATTLE  = true
  UNREAL_TIME_WHEN_TALKING = true
  # The time stops while this game switch is ON (nil = no switch).
  UNREAL_TIME_STOP_SWITCH = nil
  # true: every month changes seasons like in the Unova games, BW/B2W2.
  # false: every season is 3 months. March 1st is the start of Spring.
  GEN_5_SEASONS = false
  # true: changes which months are assigned to each season.
  # Ignored if GEN_5_SEASONS = true
  SOUTHERN_HEMISPHERE = false
  # true: allows for a blood moon every 6th moon cycle. false: to disable.
  BLOOD_MOON = true
end
