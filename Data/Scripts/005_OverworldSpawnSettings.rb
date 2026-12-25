#===============================================================================
# Overworld Pokémon (spawner) settings
#
# Wild Pokémon appear on the map near the player (from the map's encounter
# table, in PBS/encounters.txt), wander, notice the player and react, and
# disappear again after a while. Touching one starts a wild battle; balls can be
# thrown at them. See 010_Overworld_Spawner.rb for the code.
#===============================================================================
module Settings
  # A map spawns Pokémon when it has this map flag (in PBS/map_metadata.txt:
  # Flags = WildSpawn). That is the only switch there is.
  SPAWN_MAP_FLAG = "WildSpawn"

  # true: on maps where Pokémon appear, stepping in grass or caves doesn't start
  # random battles any more (fishing, Headbutt etc. still work).
  SPAWN_DISABLE_STEP_ENCOUNTERS = true

  #-----------------------------------------------------------------------------
  # How many, how often, and where
  #-----------------------------------------------------------------------------
  # How many Pokémon a map holds at most depends on its size: one for every
  # SPAWN_TILES_PER tiles (width x height), never fewer than SPAWN_MIN or more
  # than SPAWN_MAX. (The screen is 31 x 17 = 527 tiles.) Family members (see
  # SPAWN_FAMILIES) don't count.
  SPAWN_TILES_PER = 150
  SPAWN_MIN      = 2
  SPAWN_MAX      = 20
  # Exceptions: map id => maximum
  SPAWN_MAP_MAX = {
    # 12 => 3,
  }
  # Spawning fast to fill the map up: how many appear at once when the map holds
  # none, and when it holds less than a third of its maximum. (Otherwise one.)
  SPAWN_BURST_EMPTY = [4, 5]
  SPAWN_BURST_FEW   = [2, 3]
  # When the map is full but the player is further than this many tiles from
  # a Pokémon, that one goes away (without a fade) to make room near the player,
  # so that big maps aren't empty where you are. nil = never.
  SPAWN_RECYCLE_DISTANCE = 40
  # Never two spawns (or bursts) closer together than this many seconds...
  SPAWN_MIN_INTERVAL    = 20.0
  # ...plus a random extra wait of this many seconds (shorter or longer with the
  # abilities and items below; the minimum above is never reduced).
  SPAWN_EXTRA_INTERVAL  = [5.0, 30.0]
  # Wait before the first spawn after arriving on a map.
  SPAWN_FIRST_DELAY     = [4.0, 12.0]
  # Distance from the player (tiles) of a new Pokémon.
  SPAWN_MIN_DISTANCE    = 5
  SPAWN_MAX_DISTANCE    = 12
  # true: only appear outside the visible screen (the cry is still heard).
  SPAWN_OFFSCREEN_ONLY  = false
  SPAWN_TRIES = 25
  # true: print each spawn burst (map size, maximum, how many were wanted and placed)
  # to the debug console.
  SPAWN_DEBUG    = false
  # Species already on the map are avoided, if the table has others.
  SPAWN_AVOID_DUPLICATES = true

  #-----------------------------------------------------------------------------
  # Leaving
  #-----------------------------------------------------------------------------
  # Seconds without any contact with the player until a Pokémon goes away so
  # that another can appear. Contact: it noticed you, or you came within
  # SPAWN_INTERACT_DISTANCE tiles, or a ball was thrown at it.
  # A range: each Pokémon gets its own time from it, so ones that appeared together
  # don't go together. (A single number works too.)
  # The time keeps running while you are on another map (but not while the game is
  # off, in a menu or in a battle). A Pokémon whose time ran out while you were away
  # is gone when you come back.
  SPAWN_DESPAWN_TIME      = [150.0, 210.0]
  SPAWN_INTERACT_DISTANCE = 4
  # Shiny Pokémon get this many times as long. nil = shiny Pokémon never go away.
  SPAWN_SHINY_DESPAWN_MULT = 2.0
  SPAWN_FADE_TIME         = 0.8
  # A Pokémon hit by a ball is hidden while the ball shakes; if the result takes
  # longer than this many seconds it comes back out.
  SPAWN_CAPTURE_TIMEOUT   = 15.0

  #-----------------------------------------------------------------------------
  # Sound
  #-----------------------------------------------------------------------------
  # The cry when it appears: loud when close, quieter when far.
  SPAWN_CRY_ON_SPAWN = true
  SPAWN_CRY_VOLUME   = 90
  SPAWN_CRY_MIN_VOLUME = 30
  # A shiny Pokémon plays this sound effect (Audio/SE) instead of its cry (nil =
  # its cry like any other), at the same distance-dependent volume.
  SPAWN_SHINY_SE = "Shiny Spawn"

  #-----------------------------------------------------------------------------
  # Graphics (Graphics/Characters/). Which folder depends on where it spawned:
  #   :land  any other ground
  #   :swim  a water tile (the map's Water encounters)
  #   :dive  anywhere on an underwater map (see SPAWN_UNDERWATER_MAPS)
  # Each has a folder for normal and one for shiny sheets. In a folder the sheet
  # is looked for as:
  #   SPECIES_form_female, SPECIES_form, SPECIES_female, SPECIES
  # (shiny ones try the shiny folder first, then the normal one).
  #-----------------------------------------------------------------------------
  SPAWN_SPRITE_FOLDERS = {
    :land => ["OW Pokemon/",          "OW Pokemon Shiny/"],           # [normal, shiny]
    :swim => ["OW Pokemon Swimming/", "OW Pokemon Swimming Shiny/"],
    :dive => ["OW Pokemon Diving/",   "OW Pokemon Diving Shiny/"]
  }
  # true: with no sheet in the swimming/diving folders, the :land one is used.
  SPAWN_SPRITE_FALLBACK = true
  # A map is underwater when its Environment (map_metadata.txt) is Underwater, or
  # while the player is diving. Map ids of others:
  SPAWN_UNDERWATER_MAPS = []
  # true: a Pokémon without a sprite isn't spawned (another is picked). false:
  # it is spawned with SPAWN_FALLBACK_SPRITE (nil = invisible).
  SPAWN_REQUIRE_SPRITE  = true
  SPAWN_FALLBACK_SPRITE = nil

  #-----------------------------------------------------------------------------
  # Moving around
  #-----------------------------------------------------------------------------
  # How a Pokémon moves, by species and form. SPAWN_MOVEMENT_DEFAULT is for everybody;
  # SPAWN_MOVEMENT_SPECIES changes only the values it lists, for a species (:SUDOWOODO)
  # or for one form ([:PIKACHU, 1]; a form entry wins over the species entry).
  #   :radius          tiles from where it appeared that it wanders. 0 = it never
  #                    moves at all: no steps, no turning, and nothing it notices
  #                    makes it approach or flee
  #   :delay           [min, max] seconds between steps
  #   :speed           move speed (1-6) walking about
  #   :approach_speed  move speed when it walks up to you
  #   :flee_speed      move speed when it runs away
  SPAWN_MOVEMENT_DEFAULT = {
    :radius => 4, :delay => [1.5, 4.0], :speed => 2, :approach_speed => 3, :flee_speed => 4
  }
  SPAWN_MOVEMENT_SPECIES = {
    :SUDOWOODO => { :radius => 0 },
    :SNORLAX   => { :radius => 1, :delay => [6.0, 14.0], :speed => 1 }
  }
  SPAWN_APPROACH_TIME  = 10.0   # then gives up
  SPAWN_FLEE_TIME      = 5.0
  # Land Pokémon only stay on this kind of ground: false = any ground that is
  # not water, true = only the tiles with wild encounters (tall grass).
  SPAWN_LAND_STAYS_IN_ENCOUNTER_TILES = false

  #-----------------------------------------------------------------------------
  # Noticing the player. Every SPAWN_NOTICE_INTERVAL seconds a Pokémon within
  # SPAWN_NOTICE_RANGE tiles has a chance to notice you: SPAWN_NOTICE_CHANCE_NEAR when you
  # are SPAWN_NOTICE_NEAR tiles away or closer, falling to SPAWN_NOTICE_CHANCE_FAR at the
  # edge of the range, times:
  #-----------------------------------------------------------------------------
  SPAWN_NOTICE_RANGE       = 8
  SPAWN_NOTICE_INTERVAL    = 0.5
  SPAWN_NOTICE_NEAR        = 2
  SPAWN_NOTICE_CHANCE_NEAR = 0.9
  SPAWN_NOTICE_CHANCE_FAR  = 0.25
  # Skittish Pokémon (multiplier on the chance; species first, then its types).
  SPAWN_NOTICE_SPECIES = { :PIDGEY => 1.5, :PIDGEOTTO => 1.5, :PIDGEOT => 1.5 }
  SPAWN_NOTICE_TYPES   = { :FLYING => 1.3 }
  SPAWN_STILL_DELAY     = 0.6    # seconds without moving that count as standing still
  SPAWN_STILL_MULT      = 0.5    # standing still
  SPAWN_SNEAK_MULT      = 0.3    # sneaking (multiplied with the above if both)
  SPAWN_RUN_MULT        = 1.5    # running
  SPAWN_VEHICLE_MULT    = 1.3    # on a bike or a ridden Pokémon
  SPAWN_BEHIND_MULT     = 0.6    # you are behind it
  # Seconds before a Pokémon that ignored you may notice you again.
  SPAWN_NOTICE_COOLDOWN = 6.0

  # What a Pokémon does when it notices you: the chance weights of each. First
  # SPAWN_REACTION_SPECIES[species], then SPAWN_REACTION_TYPES[its first matching type],
  # then SPAWN_REACTION_DEFAULT.
  #   :ignore   goes on as if nothing happened
  #   :approach walks up to you (touching starts the battle)
  #   :flee     walks away from you
  #   :vanish   disappears
  SPAWN_REACTION_DEFAULT = { :ignore => 40, :approach => 25, :flee => 25, :vanish => 10 }
  SPAWN_REACTION_TYPES = {
    :GHOST    => { :ignore => 20, :approach => 20, :flee => 10, :vanish => 50 },
    :DARK     => { :ignore => 30, :approach => 10, :flee => 40, :vanish => 20 },
    :FIGHTING => { :ignore => 20, :approach => 60, :flee => 10, :vanish => 10 },
    :NORMAL   => { :ignore => 40, :approach => 20, :flee => 30, :vanish => 10 }
  }
  SPAWN_REACTION_SPECIES = {
    # :PIKACHU => { :ignore => 10, :approach => 70, :flee => 10, :vanish => 10 },
  }
  # Chance (%) that a Pokémon that fled disappears when it has run far enough.
  SPAWN_FLEE_VANISH_CHANCE = 60

  #-----------------------------------------------------------------------------
  # Pokémon that look like something else on the map
  #-----------------------------------------------------------------------------
  # What the map shows (and the Pokédex notes as seen) instead of the Pokémon
  # itself, until the battle starts. It also acts like the species it looks like
  # (reactions, movement, noticing). Species or [species, form] =>
  #   :map            another species from the map's table for that tile
  #   :party          the last able Pokémon of your party
  #   [:A, :B, ...]   one of these
  # Needs a sheet for the species it turns out to be.
  SPAWN_DISGUISES = {
    :DITTO   => :map,
    :ZORUA   => :map,
    :ZOROARK => :party
  }
  # In battle, a disguised Pokémon keeps its disguise: Zorua/Zoroark (Illusion) show
  # the other species until they are hit; a Ditto (Imposter) shows it in the intro and
  # turns back into Ditto as the battle starts. false: the battle shows the real Pokémon.
  SPAWN_BATTLE_DISGUISE = true
  # The message when a disguised Ditto turns back ("The wild Pidgey was really Ditto!").
  SPAWN_REVEAL_MESSAGE = true
  # A shiny disguised Pokémon doesn't play the shiny sound (it would give it away)
  SPAWN_DISGUISE_HIDES_SHINY = true

  #-----------------------------------------------------------------------------
  # Family groups
  #-----------------------------------------------------------------------------
  # When one of these species is picked, it spawns with others around it. The
  # leader is an ordinary spawn and counts towards the map's maximum; the members
  # don't count. Species or [species, form] =>
  #   :chance    % of its spawns that bring a family (default 100)
  #   :radius    tiles around the leader where members are put (default 3)
  #   :members   a list of { :species, :count, :level }
  #                :count  a number or a range (4..5)
  #                :level  a number, or a range relative to the leader's
  #                        level (-3..-1); default: the leader's level
  # Members wander near where they appeared, as their species does, and are
  # alerted when one of the family notices you (SPAWN_FAMILY_ALERT). If the leader goes
  # away they stay until their own time is up.
  SPAWN_FAMILIES = {
    :BISHARP => { :chance => 100, :radius => 3,
                  :members => [{ :species => :PAWNIARD, :count => 4..5, :level => -4..-2 }] }
  }
  SPAWN_FAMILY_ALERT = true
end
