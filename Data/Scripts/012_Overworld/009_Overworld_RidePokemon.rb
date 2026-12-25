#===============================================================================
# Ride Pokémon
#
#   1. Riding: like the bike, but on a Pokémon from the party. Travel speed
#      depends on the species/form of the Pokémon being ridden.
#   2. Surf and dive speeds that depend on the Pokémon that used Surf/Dive.
#   3. Soaring: a ridden Pokémon that can soar lifts the player 2 tiles into the
#      air. The player flies over most terrain (even impassable terrain), but
#      only after a game switch has been turned on.
#   4. Ride abilities: a ridden Pokémon does the job of an HM by itself (Cut,
#      Rock Smash, Strength, Flash, Defog, Rock Climb, Waterfall, Whirlpool...).
#   5. Sludge piles, whirlpools, rock climbing and Defog.
#
# The settings (Settings::RIDE_DATA and the rest) are in 002_OverworldSettings.rb.
# The saved state is in PokemonGlobalMetadata (ride_mount, surf_mount, ...). The
# parts that change how the player moves are in Game_Player; the ride button is
# in Scene_Map#update_input.
#===============================================================================

#===============================================================================
# Data look-up
#===============================================================================
# Returns the DATA entry for a Pokémon, a mount record (see pbRideRecordFor), or
# nil.
def pbRideEntry(subject)
  return nil if !subject
  if subject.is_a?(Hash)
    key, species, form = subject[:key], subject[:species], subject[:form]
  else
    key     = subject.species_data.id
    species = subject.species
    form    = subject.form
  end
  return Settings::RIDE_DATA[key] || Settings::RIDE_DATA[[species, form]] || Settings::RIDE_DATA[species]
end

# Whether the ridden Pokémon has a ride ability (see Settings::RIDE_DATA). Not while soaring,
# except Flash.
def pbRideAbility?(ability)
  record = pbRideAbilityRecord(ability)
  return false if !record
  return false if pbSoaring? && ability != :flash
  list = pbRideEntry(record)&.[](:abilities)
  return list.is_a?(Array) && list.include?(ability)
end

# Which Pokémon record an ability is read from (nil if none right now).
def pbRideAbilityRecord(ability)
  return nil if !$PokemonGlobal
  if Settings::RIDE_SURF_ABILITIES.include?(ability)
    return $PokemonGlobal.surfing ? $PokemonGlobal.surf_mount : nil
  end
  return pbRiding? ? pbRideRecord : nil
end

# A cosmetic ride (:none): the player moves exactly as on foot.
def pbCosmeticRide?(record = nil)
  record ||= pbRideRecord
  list = pbRideEntry(record)&.[](:abilities)
  return list.is_a?(Array) && list.include?(:none)
end

# Whether the ridden Pokémon changes how the player moves (not :none).
def pbRideMovesPlayer?
  return pbRiding? && !pbCosmeticRide?
end

def pbRideClampSpeed(value)
  return nil if !value.is_a?(Numeric)
  return [[value.to_f, Settings::RIDE_MIN_SPEED].max, Settings::RIDE_MAX_SPEED].min
end

# Whether a Pokémon in the party could be ridden right now.
def pbCanRide?(pkmn)
  return false if !pkmn || pkmn.egg? || pkmn.fainted?
  return true if pbCosmeticRide?(pbRideRecordFor(pkmn))
  return !pbRideClampSpeed(pbRideEntry(pkmn)&.[](:ride)).nil?
end

def pbCanSoar?(subject)
  entry = pbRideEntry(subject)
  return false if !entry
  return !pbRideClampSpeed(entry[:ride]).nil? && !pbRideClampSpeed(entry[:soar]).nil?
end

# A small hash identifying the Pokémon (safe to save with the game).
def pbRideRecordFor(pkmn)
  return nil if !pkmn
  return { :id => pkmn.personalID, :key => pkmn.species_data.id,
           :species => pkmn.species, :form => pkmn.form }
end

# The Pokémon a record refers to, if it is still in the party.
def pbRideLivePokemon(record)
  return nil if !record || !$player
  return $player.party.find { |pkmn| pkmn.personalID == record[:id] }
end

def pbRiding?
  return !$PokemonGlobal&.ride_mount.nil?
end

def pbSoaring?
  return $PokemonGlobal&.soaring == true && pbRiding?
end

def pbRideRecord
  return $PokemonGlobal&.ride_mount
end

# The speed multiplier for a kind of travel (:ride, :soar, :surf, :dive), or
# nil to leave the stock speed alone.
def pbRideSpeedMultiplier(kind)
  case kind
  when :ride
    return nil if pbCosmeticRide?
    return pbRideClampSpeed(pbRideEntry(pbRideRecord)&.[](:ride))
  when :soar then return pbRideClampSpeed(pbRideEntry(pbRideRecord)&.[](:soar))
  when :surf then return pbRideClampSpeed(pbRideEntry($PokemonGlobal&.surf_mount)&.[](:surf))
  when :dive then return pbRideClampSpeed(pbRideEntry($PokemonGlobal&.dive_mount)&.[](:dive))
  end
  return nil
end

#===============================================================================
# Maps
#===============================================================================

def pbMapAllowsRide?(map_id)
  meta = GameData::MapMetadata.try_get(map_id)
  return false if !meta
  return false if meta.has_flag?(Settings::RIDE_MAP_FLAG_DENY)
  return true if !Settings::RIDE_FOLLOWS_BIKE_RULES
  return (meta.always_bicycle || meta.can_bicycle || meta.outdoor_map) ? true : false
end

def pbMapAllowsSoar?(map_id)
  meta = GameData::MapMetadata.try_get(map_id)
  return false if !meta
  return false if !meta.outdoor_map
  return false if Settings::SOAR_MAP_FLAGS_DENY.any? { |flag| meta.has_flag?(flag) }
  return true
end

def pbSoarUnlocked?
  return true if Settings::SOAR_SWITCH.nil?
  return $game_switches[Settings::SOAR_SWITCH] == true
end

def pbNoSoarTile?(map, x, y)
  return Settings::NO_SOAR_TERRAINS.include?(map.terrain_tag(x, y).id)
end

#===============================================================================
# Player graphics. For a ridden Pokémon the player's walking sheet name (minus a
# trailing "_walk") is combined with the Pokémon:
#   <player>_ride_<ID>_<form>, <player>_ride_<ID>, <player>_ride
#   <player>_soar_<ID>_<form>, <player>_soar_<ID>, <player>_soar
# The first one that exists is used (outfit variants as usual: add _<outfit>).
# Soaring falls back to the riding sheet, riding falls back to the bike sheet.
#===============================================================================

def pbRideCharsetCandidates(kind, record)
  meta = GameData::PlayerMetadata.get($player&.character_ID || 1)
  base = meta.walk_charset.to_s.sub(/_walk\z/i, "")
  kinds = (kind == :soar) ? [:soar, :ride] : [:ride]
  ret = []
  kinds.each do |k|
    if record
      ret.push("#{base}_#{k}_#{record[:key]}")
      ret.push("#{base}_#{k}_#{record[:species]}_#{record[:form]}")
      ret.push("#{base}_#{k}_#{record[:species]}")
    end
    ret.push("#{base}_#{k}")
  end
  ret.push(meta.cycle_charset)
  return ret
end

def pbRideCharset(kind, record)
  outfit = $player&.outfit || 0
  pbRideCharsetCandidates(kind, record).each do |name|
    next if !name
    return name if pbResolveBitmap("Graphics/Characters/" + name) ||
                   pbResolveBitmap("Graphics/Characters/" + name + "_" + outfit.to_s)
  end
  # No ride sheet found: the bike sheet
  return pbRideCharsetCandidates(kind, record).last
end

#===============================================================================
# Which kind of travel a movement type is, given the current state
#===============================================================================

# Which kind of travel a movement type is, given the current state.
def pbRideMovementKind(type)
  return nil if !$PokemonGlobal
  return :soar if pbSoaring? && ![:fishing, :surf_fishing].include?(type)
  return :ride if pbRiding? && [:walking, :running, :walking_stopped, :jumping].include?(type)
  return :dive if $PokemonGlobal.diving && [:diving, :diving_fast, :diving_stopped].include?(type)
  return :surf if $PokemonGlobal.surfing && [:surfing, :surfing_fast, :surfing_stopped].include?(type)
  return nil
end

#===============================================================================
# Getting on and off
#===============================================================================

# Returns nil if the player can mount, otherwise the reason (a message).
def pbRideMountProblem
  return _INTL("Can't use that here.") if $PokemonGlobal.surfing || $PokemonGlobal.diving
  return _INTL("It can't be used when you have someone with you.") if !$game_player.can_ride_vehicle_with_follower?
  return _INTL("Can't use that here.") if !pbMapAllowsRide?($game_map.map_id)
  tag = $game_player.pbTerrainTag
  return _INTL("Can't use that here.") if Settings::RIDE_BLOCKED_BY_MUST_WALK && (tag.must_walk || tag.must_walk_or_run)
  return _INTL("You have no Pokémon that can be ridden.") if $player.party.none? { |pkmn| pbCanRide?(pkmn) }
  return nil
end

def pbRideMount(pkmn)
  return false if !pbCanRide?(pkmn)
  $PokemonGlobal.bicycle = false
  $PokemonGlobal.ride_mount = pbRideRecordFor(pkmn)
  $PokemonGlobal.soaring = false
  pbUpdateVehicle
  pbSEPlay("Bicycle") if !pbCosmeticRide?
  pbPokeRadarCancel
  return true
end

# Gets off. If the player is soaring, lands first (and stays in the air if
# there is nowhere to land).
def pbRideDismount(show_messages = true)
  return false if !pbRiding?
  if pbSoaring?
    return false if !pbSoarLand(show_messages)
  end
  $PokemonGlobal.ride_mount = nil
  pbUpdateVehicle
  return true
end

# Opens the party screen and mounts the chosen Pokémon. mode :soar only lists
# Pokémon that can soar (used while surfing: the player takes off from the
# water).
def pbRideChooseAndMount(mode = :ride)
  able = proc { |pkmn| pbCanRide?(pkmn) && (mode != :soar || pbCanSoar?(pkmn)) }
  chosen = -1
  if Settings::RIDE_CHOOSER == :list
    chosen = pbRideChooseFromList(able)
  else
    pbFadeOutIn do
      screen = UI::Party.new($player.party, mode: :choose_pokemon)
      screen.set_help_text((mode == :soar) ? _INTL("Choose a Pokémon to soar with.") : _INTL("Choose a Pokémon to ride."))
      screen.set_able_annotation_proc(able, [true],
                                      { true => (mode == :soar) ? _INTL("Can Soar") : _INTL("Can Ride") })
      chosen = screen.choose_pokemon
    end
  end
  return false if chosen.nil? || chosen < 0
  pkmn = $player.party[chosen]
  if !able.call(pkmn)
    pbMessage((mode == :soar) ? _INTL("{1} can't soar.", pkmn.name) : _INTL("{1} can't be ridden.", pkmn.name))
    return false
  end
  return pbRideMountFromSurf(pkmn) if $PokemonGlobal.surfing
  return pbRideMount(pkmn)
end

# A list of the Pokémon that can do it, in the style of the Ready Menu (the one
# with the HM Pokémon): their icon and name on buttons at the left of the map.
# Returns the party index chosen, or -1 if it was cancelled.
def pbRideChooseFromList(able)
  entries = []
  $player.party.each_with_index do |pkmn, i|
    entries.push([nil, pkmn.name, true, i]) if pkmn && !pkmn.egg? && able.call(pkmn)
  end
  return -1 if entries.empty?
  # (The Ready Menu remembers where its cursor was: this list leaves that alone.)
  memory = $bag.ready_menu_selection
  saved = memory.dup
  memory[0] = 0
  memory[2] = 0
  ret = -1
  $game_temp.in_menu = true
  $game_map.update
  scene = PokemonReadyMenu_Scene.new
  begin
    scene.pbStartScene([entries, []])
    ret = scene.pbShowCommands
    scene.pbEndScene
  ensure
    memory.replace(saved)
    $game_temp.in_menu = false
  end
  return -1 if ret == -1 || !ret.is_a?(Array)
  return entries[ret[1]][3]
end

# Whether the player could take off from the water: surfing (not diving), a
# Pokémon that can soar, soaring unlocked and allowed on this map.
def pbSoarFromSurfProblem
  return _INTL("Can't use that here.") if !$PokemonGlobal.surfing || $PokemonGlobal.diving
  return _INTL("It can't be used when you have someone with you.") if !$game_player.can_ride_vehicle_with_follower?
  return _INTL("You can't soar here.") if !pbSoarUnlocked? || !pbMapAllowsSoar?($game_map.map_id)
  return _INTL("You have no Pokémon that can soar.") if $player.party.none? { |pkmn| pbCanRide?(pkmn) && pbCanSoar?(pkmn) }
  return nil
end

# Leaves the water on a Pokémon that can soar and takes off straight away
# (riding on the water itself isn't possible).
def pbRideMountFromSurf(pkmn)
  return false if !pbCanRide?(pkmn) || !pbCanSoar?(pkmn) || pbSoarFromSurfProblem
  g = $PokemonGlobal
  g.surfing = false
  g.surf_mount = nil
  g.bicycle = false
  g.ride_mount = pbRideRecordFor(pkmn)
  g.soaring = false
  $game_map.autoplayAsCue   # Back to the map's normal BGM
  pbUpdateVehicle
  pbPokeRadarCancel
  if !pbSoarTakeOff(false)
    g.ride_mount = nil
    g.surfing = true
    pbUpdateVehicle
    return false
  end
  return true
end

# What Settings::RIDE_BUTTON would do now: :dismount, :mount, :mount_soar, or nil.
def pbRideButtonAction
  #return nil if Settings::RIDE_REQUIRE_ITEM && Settings::RIDE_ITEM && !($bag && $bag.has?(Settings::RIDE_ITEM))
  return :dismount if pbRiding?
  return nil if !$PokemonGlobal || $PokemonGlobal.diving
  if $PokemonGlobal.surfing
    return pbSoarFromSurfProblem.nil? ? :mount_soar : nil
  end
  return pbRideMountProblem.nil? ? :mount : nil
end

# Called when Settings::RIDE_BUTTON is pressed on the map. Returns true if the press was
# used up (so the Ready Menu shouldn't also open).
def pbHandleRideButton
  action = pbRideButtonAction
  return false if action.nil?
  gp = $game_player
  return true if gp.soar_busy? || gp.moving? || gp.jumping? || gp.move_route_forcing ||
                 gp.bumping_into_object? || pbMapInterpreterRunning? ||
                 $game_temp.in_menu || $game_temp.in_battle || $game_temp.message_window_showing
  case action
  when :dismount   then pbRideDismount
  when :mount      then pbRideChooseAndMount(:ride)
  when :mount_soar then pbRideChooseAndMount(:soar)
  end
  return true
end

# For events: gets on/off like the button does, with messages when it can't.
def pbRideMenu
  return pbRideDismount if pbRiding?
  if $PokemonGlobal.surfing
    problem = pbSoarFromSurfProblem
    return pbMessage(problem) && false if problem
    return pbRideChooseAndMount(:soar)
  end
  problem = pbRideMountProblem
  return pbMessage(problem) && false if problem
  return pbRideChooseAndMount(:ride)
end

#===============================================================================
# Soaring
#===============================================================================

# The Pokémon that will use Surf: the ridden one if it knows Surf, otherwise
# the first one in the party that does.
def pbRideSurfPokemon
  ridden = pbRideLivePokemon(pbRideRecord)
  return ridden if ridden && !ridden.egg? && ridden.hasMove?(:SURF)
  return $player.get_pokemon_with_move(:SURF)
end

# Whether the player could start surfing from here (badge, Surf in the party,
# map and followers), without any message.
def pbCanSurfNow?
  return false if !$game_player.can_ride_vehicle_with_follower?
  return false if $game_map.metadata&.always_bicycle
  return false if !pbCheckHiddenMoveBadge(Settings::BADGE_FOR_SURF, false)
  return !pbRideSurfPokemon.nil? || $DEBUG
end

# What the player's current tile allows when coming down from a flight:
# :ground, :water (start surfing), or nil (can't land).
def pbSoarLandingKind
  gp = $game_player
  tag = $game_map.terrain_tag(gp.x, gp.y)
  return nil if tag.ledge || tag.waterfall || tag.waterfall_crest || tag.ice ||
                Settings::NO_SOAR_TERRAINS.include?(tag.id)
  $game_map.events.each_value do |event|
    next if !event.at_coordinate?(gp.x, gp.y)
    next if event.through || event.character_name == ""
    return nil
  end
  if tag.can_surf_freely
    return (Settings::SOAR_LAND_ON_WATER && pbCanSurfNow?) ? :water : nil
  end
  return nil if tag.can_surf
  return nil if !$game_map.playerPassable?(gp.x, gp.y, 0, gp)
  return :ground
end

# Whether the player's current tile is somewhere to touch down.
def pbCanLandHere?
  return !pbSoarLandingKind.nil?
end

def pbSoarAnimateLift(target)
  gp = $game_player
  gp.soar_lift_target = target
  deadline = System.uptime + Settings::SOAR_RISE_TIME * 3
  while gp.soar_lift != target && System.uptime < deadline
    Graphics.update
    Input.update
    pbUpdateSceneMap
    gp.step_soar_lift
  end
  gp.soar_lift = target
end

def pbSoarTakeOff(show_messages = true)
  return false if pbSoaring? || !pbRiding?
  if !pbCanSoar?(pbRideRecord) || !pbSoarUnlocked? || !pbMapAllowsSoar?($game_map.map_id)
    pbMessage(_INTL("You can't soar here.")) if show_messages
    return false
  end
  gp = $game_player
  gp.soar_busy = true
  begin
    $PokemonGlobal.soaring = true
    pbUpdateVehicle
    pbSEPlay("Player jump")
    pbSoarAnimateLift(Settings::SOAR_HEIGHT)
  ensure
    gp.soar_busy = false
  end
  return true
end

def pbSoarLand(show_messages = true)
  return true if !pbSoaring?
  kind = pbSoarLandingKind
  if kind.nil?
    if show_messages
      pbPlayBuzzerSE
      tag = $game_map.terrain_tag($game_player.x, $game_player.y)
      if tag.can_surf_freely && Settings::SOAR_LAND_ON_WATER
        pbMessage(_INTL("You need a Pokémon that knows Surf to land on water."))
      else
        pbMessage(_INTL("There's nowhere to land here."))
      end
    end
    return false
  end
  gp = $game_player
  gp.soar_busy = true
  begin
    pbSoarAnimateLift(0)
    if kind == :water
      pbSoarFinishWaterLanding
    else
      $PokemonGlobal.soaring = false
      pbUpdateVehicle
    end
    pbSEPlay("Player jump")
  ensure
    gp.soar_busy = false
  end
  return true
end

# Landing on water: the ride ends and surfing begins, with the Pokémon that
# knows Surf.
def pbSoarFinishWaterLanding
  g = $PokemonGlobal
  pkmn = pbRideSurfPokemon
  g.soaring = false
  g.ride_mount = nil
  g.bicycle = false
  g.surf_mount = pbRideRecordFor(pkmn)
  g.surfing = true
  $stats.surf_count += 1 if $stats.respond_to?(:surf_count)
  $PokemonEncounters&.reset_step_count
  pbUpdateVehicle
  surf_bgm = GameData::Metadata.get.surf_BGM
  pbCueBGM(surf_bgm, 0.5) if surf_bgm
end

# Called when a ridden player bumps into something. Returns true if the bump
# was water that can be surfed on (the surf itself starts from the map's next
# update, see pbRunAutoSurf, because it shows messages).
def pbRequestAutoSurf
  return false if !Settings::RIDE_AUTO_SURF || !pbRideMovesPlayer? || pbSoaring?
  gp = $game_player
  return false if $PokemonGlobal.surfing || $PokemonGlobal.diving || gp.move_route_forcing
  return false if !gp.pbFacingTerrainTag.can_surf_freely
  return false if !$game_map.passable?(gp.x, gp.y, gp.direction, gp)
  return false if !pbCanSurfNow?
  $game_temp.ride_auto_surf_requested = true
  return true
end

def pbRunAutoSurf
  return if !$game_temp.ride_auto_surf_requested
  gp = $game_player
  return if gp.moving? || gp.jumping? || pbMapInterpreterRunning? || $game_temp.message_window_showing
  $game_temp.ride_auto_surf_requested = false
  return if !pbRiding? || pbSoaring? || !gp.pbFacingTerrainTag.can_surf_freely
  if Settings::RIDE_AUTO_SURF_CONFIRM
    pbSurf
    return
  end
  pkmn = pbRideSurfPokemon
  name = pkmn ? pkmn.name : $player.name
  pbMessage(_INTL("{1} used {2}!", name, GameData::Move.get(:SURF).name))
  pbCancelVehicles
  pbHiddenMoveAnimation(pkmn)
  surf_bgm = GameData::Metadata.get.surf_BGM
  pbCueBGM(surf_bgm, 0.5) if surf_bgm
  $game_temp.ride_pending_surf = pkmn
  begin
    pbStartSurfing
  ensure
    $game_temp.ride_pending_surf = nil
  end
end

# Called when Settings::SOAR_BUTTON is pressed on the map. Returns true if the press was
# used up (so the Ready Menu etc. shouldn't also react to it).
def pbHandleSoarButton
  return false if !pbRiding?
  gp = $game_player
  if !pbSoaring?
    return false if !pbCanSoar?(pbRideRecord)
    return false if !pbSoarUnlocked?   # Soaring is locked until Settings::SOAR_SWITCH is ON
  end
  # Busy: swallow the press without doing anything
  return true if gp.soar_busy?
  return true if gp.moving? || gp.jumping? || gp.move_route_forcing || gp.bumping_into_object? || pbMapInterpreterRunning? ||
                 $game_temp.in_menu || $game_temp.in_battle || $game_temp.message_window_showing
  if pbSoaring?
    pbSoarLand
  else
    pbSoarTakeOff
  end
  return true
end

# Used when a transfer or script ends the flight without landing animation.
def pbResetFlight
  $PokemonGlobal.soaring = false if $PokemonGlobal
  gp = $game_player
  return if !gp
  gp.soar_lift_target = 0
  gp.soar_lift = 0
end

#===============================================================================
# Ride abilities: events, sludge piles and Flash
#===============================================================================

def pbRideEventGone?(event)
  return true if !event
  return event.instance_variable_get(:@erased) == true
end

def pbRideAbilityForEvent(event)
  return nil if pbRideEventGone?(event)
  return :sludge if event.name[Settings::SLUDGE_EVENT_NAME]
  return :whirlpool if event.name[Settings::WHIRLPOOL_EVENT_NAME]
  Settings::RIDE_ABILITY_EVENTS.each { |(pattern, ability)| return ability if event.name[pattern] }
  return nil
end

# Called when the player runs into something. Returns true if the Pokémon
# (ridden, or the one surfing) is going to deal with it for the player.
def pbRequestAbilityEvent
  return false if pbSoaring?
  gp = $game_player
  return false if gp.move_route_forcing || $PokemonGlobal.diving
  surfing = $PokemonGlobal.surfing ? true : false
  # Waterfalls are terrain, not events
  if surfing && gp.direction == 8 && pbRideAbility?(:waterfall)
    tag = gp.pbFacingTerrainTag
    if tag.waterfall || tag.waterfall_crest
      $game_temp.ride_ability_event = [nil, :waterfall]
      return true
    end
  end
  event = gp.pbFacingEvent
  ability = pbRideAbilityForEvent(event)
  return false if !ability
  return false if Settings::RIDE_SURF_ABILITIES.include?(ability) != surfing   # water jobs only on water
  return false if !pbRideAbility?(ability)
  $game_temp.ride_ability_event = [event, ability]
  return true
end

# Runs from the map scene, when nothing else is going on.
def pbRunAbilityEvent
  return if !$game_temp.ride_ability_event
  gp = $game_player
  return if gp.moving? || gp.jumping? || pbMapInterpreterRunning? ||
            $game_temp.message_window_showing || $game_temp.in_menu
  event, ability = $game_temp.ride_ability_event
  $game_temp.ride_ability_event = nil
  return if pbSoaring? || !pbRideAbility?(ability)
  if ability == :waterfall
    tag = gp.pbFacingTerrainTag
    pbAscendWaterfall if gp.direction == 8 && (tag.waterfall || tag.waterfall_crest)
    return
  end
  return if pbRideEventGone?(event)
  return if gp.pbFacingEvent != event
  case ability
  when :sludge
    pbWashSludge(event)
  when :whirlpool
    pbDispelWhirlpool(event)
  else
    # Cut trees and rocks have their own event pages (they usually call
    # pbCut / pbRockSmash and then pbSmashThisEvent). Start the page like the
    # action button would; pbCut / pbRockSmash skip their question below.
    started = gp.check_event_trigger_there([0])
    if !started
      # An event without a page for it: just break it
      pbSmashEvent(event)
    end
  end
end

def pbSurfMover
  return $player.get_pokemon_with_move(:SURF)
end

def pbWashSludge(event)
  pbSEPlay(Settings::SLUDGE_SE) if Settings::SLUDGE_SE
  pbSmashEvent(event)
end

# Action button on a sludge pile (from the interact handler below).
def pbInteractSludge(event)
  return false if pbRideEventGone?(event) || !event.name[Settings::SLUDGE_EVENT_NAME]
  return false if $PokemonGlobal.surfing || $PokemonGlobal.diving || pbSoaring?
  badge_ok = pbCheckHiddenMoveBadge(Settings::BADGE_FOR_SURF, false)
  mover = pbSurfMover
  if !badge_ok || (!$DEBUG && !mover)
    pbMessage(_INTL("It's a pile of sludge. A Pokémon may be able to wash it away."))
    return false
  end
  if pbRideAbility?(:sludge)
    pbWashSludge(event)
    return true
  end
  if pbConfirmMessage(_INTL("This sludge looks like it can be washed away!\nWould you like to use Surf?"))
    name = mover ? mover.name : $player.name
    pbMessage(_INTL("{1} used {2}!", name, GameData::Move.get(:SURF).name))
    pbHiddenMoveAnimation(mover)
    pbWashSludge(event)
    return true
  end
  return false
end

def pbUpdateAutoFlash
  g = $PokemonGlobal
  return if !g || !$scene.is_a?(Scene_Map)
  darkness = $game_temp&.darkness_sprite
  return if !darkness || darkness.disposed?
  dark = $game_map.metadata&.dark_map
  wanted = dark && pbRideAbility?(:flash)
  if wanted && !g.flashUsed
    g.flashUsed = true
    g.auto_flash = true
    $game_temp.ride_flash_tween = [darkness.radius, darkness.radiusMax, System.uptime]
  elsif g.auto_flash && !wanted
    g.auto_flash = false
    if g.flashUsed
      g.flashUsed = false
      $game_temp.ride_flash_tween = [darkness.radius, darkness.radiusMin, System.uptime]
    end
  end
  if $game_temp.ride_flash_tween
    from, to, start = $game_temp.ride_flash_tween
    t = [(System.uptime - start) / Settings::RIDE_FLASH_TIME, 1.0].min
    darkness.radius = from + ((to - from) * t)
    $game_temp.ride_flash_tween = nil if t >= 1.0
  end
end

#===============================================================================
# Whirlpools (and waterfalls)
#===============================================================================

def pbWhirlpoolMover
  return $player.get_pokemon_with_move(:WHIRLPOOL)
end

def pbDispelWhirlpool(event)
  pbSEPlay(Settings::WHIRLPOOL_SE) if Settings::WHIRLPOOL_SE
  pbSmashEvent(event)
end

# Action button on a whirlpool. Returns true if it was dealt with.
def pbInteractWhirlpool(event)
  return false if pbRideEventGone?(event) || !event.name[Settings::WHIRLPOOL_EVENT_NAME]
  return false if !$PokemonGlobal.surfing || pbSoaring?
  badge_ok = pbCheckHiddenMoveBadge(Settings::BADGE_FOR_WHIRLPOOL, false)
  mover = pbWhirlpoolMover
  if !badge_ok || (!$DEBUG && !mover && !pbRideAbility?(:whirlpool))
    pbMessage(_INTL("A whirlpool is swirling here. A Pokémon may be able to dispel it."))
    return false
  end
  if pbRideAbility?(:whirlpool)
    pbDispelWhirlpool(event)
    return true
  end
  if pbConfirmMessage(_INTL("A whirlpool is swirling here.\nWould you like to use Whirlpool?"))
    name = mover ? mover.name : $player.name
    pbMessage(_INTL("{1} used {2}!", name, GameData::Move.get(:WHIRLPOOL).name))
    pbHiddenMoveAnimation(mover)
    pbDispelWhirlpool(event)
    return true
  end
  return false
end

def pbFacingWhirlpool
  event = $game_player.pbFacingEvent
  return nil if pbRideEventGone?(event) || !event.name[Settings::WHIRLPOOL_EVENT_NAME]
  return event
end

#===============================================================================
# Rock Climb
#===============================================================================

def pbClimbTagAt?(x, y)
  return false if !$game_map || !$game_map.valid?(x, y)
  return $game_map.terrain_tag(x, y).id == :RockClimb
end

def pbClimbingAllowed?
  return true if $PokemonGlobal&.rock_climbing
  return pbRideAbility?(:rock_climb)
end

def pbOnClimbTile?
  gp = $game_player
  return false if !gp
  return pbClimbTagAt?(gp.x, gp.y)
end

def pbClimbEventBlocks?(character, x, y)
  $game_map.events.each_value do |event|
    next if event.through || !event.at_coordinate?(x, y)
    return true if event.character_name != ""
  end
  return false
end

# Called from Game_Player#passable?. Returns true/false to decide, or nil to
# leave it to the stock rules (no rock involved).
def pbClimbPassable(character, x, y, new_x, new_y, dir)
  return nil if !$game_map || !$game_map.valid?(new_x, new_y) || !$game_map.valid?(x, y)
  return nil if character.through
  here  = pbClimbTagAt?(x, y)
  there = pbClimbTagAt?(new_x, new_y)
  return nil if !here && !there
  if there
    return false if !pbClimbingAllowed?
    return !pbClimbEventBlocks?(character, new_x, new_y)
  end
  # Stepping off the rock onto the ground: only the ground has to be free
  return false if !$game_map.passable?(new_x, new_y, 10 - dir, character)
  return !pbClimbEventBlocks?(character, new_x, new_y)
end

def pbStartClimb
  gp = $game_player
  return false if gp.moving? || gp.jumping?
  $PokemonGlobal.rock_climbing = true
  gp.move_forward
  return true
end

def pbRockClimbMover
  return $player.get_pokemon_with_move(:ROCKCLIMB)
end

def pbFacingRock?
  return $game_player.pbFacingTerrainTag.id == :RockClimb
end

# Action button facing climbable rock without the ability.
def pbInteractRockClimb
  return false if !pbFacingRock? || pbSoaring?
  gp = $game_player
  return false if $PokemonGlobal.surfing || $PokemonGlobal.diving || pbOnClimbTile?
  if pbRideAbility?(:rock_climb)
    return pbStartClimb
  end
  badge_ok = pbCheckHiddenMoveBadge(Settings::BADGE_FOR_ROCK_CLIMB, false)
  mover = pbRockClimbMover
  if !badge_ok || (!$DEBUG && !mover)
    pbMessage(_INTL("A wall of rock. A Pokémon may be able to climb it."))
    return false
  end
  if pbConfirmMessage(_INTL("This rock wall looks climbable.\nWould you like to use Rock Climb?"))
    name = mover ? mover.name : $player.name
    pbMessage(_INTL("{1} used {2}!", name, GameData::Move.get(:ROCKCLIMB).name))
    pbHiddenMoveAnimation(mover)
    return pbStartClimb
  end
  return false
end

# The climb ends when the player is back on the ground.
def pbUpdateClimbFlag
  g = $PokemonGlobal
  return if !g || !g.rock_climbing || !$game_player
  return if $game_player.moving? || $game_player.jumping?
  g.rock_climbing = false if !pbOnClimbTile?
end

#===============================================================================
# Defog
#===============================================================================

def pbDefogMap?
  return $game_map.metadata&.has_flag?(Settings::DEFOG_MAP_FLAG) ? true : false
end

def pbFogLayer?
  return !$game_map.fog_name.to_s.empty? && $game_map.fog_opacity.to_f > 0
end

def pbFogWeather?
  type = $game_screen.weather_type
  return false if !type || type == :None
  return GameData::Weather.get(type).category == :Fog
end

def pbFogPresent?
  return pbFogLayer? || pbFogWeather?
end

# Clears the fog (what is there of it).
def pbClearFog
  frames = (Settings::DEFOG_FADE_TIME * 20).round   # fog changes count 20 per second
  $game_map.start_fog_opacity_change(0, frames) if pbFogLayer?
  $game_screen.weather(:None, 0, frames) if pbFogWeather?
end

def pbUpdateAutoDefog
  return if !$PokemonGlobal || !$game_map || !$scene.is_a?(Scene_Map)
  if !pbFogPresent?
    $game_temp.ride_auto_defog_done = false
    return
  end
  return if $game_temp.ride_auto_defog_done
  return if !pbRideAbility?(:defog) || !pbDefogMap?
  $game_temp.ride_auto_defog_done = true
  pbClearFog
end

#===============================================================================
# Hooks
#===============================================================================
# The action button on a sludge pile, a whirlpool or climbable rock
EventHandlers.add(:on_player_interact, :ride_sludge_pile,
  proc {
    event = $game_player.pbFacingEvent
    pbInteractSludge(event) if event && event.name[Settings::SLUDGE_EVENT_NAME]
  }
)

EventHandlers.add(:on_player_interact, :ride_whirlpool,
  proc {
    event = $game_player.pbFacingEvent
    pbInteractWhirlpool(event) if event && event.name[Settings::WHIRLPOOL_EVENT_NAME]
  }
)

EventHandlers.add(:on_player_interact, :ride_rock_climb,
  proc { pbInteractRockClimb if pbFacingRock? }
)

# Every frame: the ridden Pokémon's Flash and Defog, and the end of a climb
EventHandlers.add(:on_frame_update, :ride_auto_flash,
  proc { pbUpdateAutoFlash }
)

EventHandlers.add(:on_frame_update, :ride_auto_defog,
  proc { pbUpdateAutoDefog }
)

EventHandlers.add(:on_frame_update, :ride_rock_climb_flag,
  proc { pbUpdateClimbFlag }
)

#===============================================================================
# Field moves: Defog, Whirlpool and Rock Climb (from the party screen / Ready
# Menu)
#===============================================================================
HiddenMoveHandlers::CanUseMove.add(:DEFOG, proc { |move, pkmn, showmsg|
  next false if !pbCheckHiddenMoveBadge(Settings::BADGE_FOR_DEFOG, showmsg)
  if !pbDefogMap? || !pbFogPresent?
    pbMessage(_INTL("You can't use that here.")) if showmsg
    next false
  end
  next true
})

HiddenMoveHandlers::UseMove.add(:DEFOG, proc { |move, pokemon|
  if !pbHiddenMoveAnimation(pokemon)
    pbMessage(_INTL("{1} used {2}!", pokemon.name, GameData::Move.get(move).name))
  end
  pbClearFog
  next true
})

HiddenMoveHandlers::CanUseMove.add(:WHIRLPOOL, proc { |move, pkmn, showmsg|
  next false if !pbCheckHiddenMoveBadge(Settings::BADGE_FOR_WHIRLPOOL, showmsg)
  if !$PokemonGlobal.surfing || !pbFacingWhirlpool
    pbMessage(_INTL("You can't use that here.")) if showmsg
    next false
  end
  next true
})

HiddenMoveHandlers::UseMove.add(:WHIRLPOOL, proc { |move, pokemon|
  if !pbHiddenMoveAnimation(pokemon)
    pbMessage(_INTL("{1} used {2}!", pokemon.name, GameData::Move.get(move).name))
  end
  event = pbFacingWhirlpool
  pbDispelWhirlpool(event) if event
  next true
})

HiddenMoveHandlers::CanUseMove.add(:ROCKCLIMB, proc { |move, pkmn, showmsg|
  next false if !pbCheckHiddenMoveBadge(Settings::BADGE_FOR_ROCK_CLIMB, showmsg)
  if $PokemonGlobal.surfing || $PokemonGlobal.diving || pbOnClimbTile? || !pbFacingRock?
    pbMessage(_INTL("You can't use that here.")) if showmsg
    next false
  end
  next true
})

HiddenMoveHandlers::UseMove.add(:ROCKCLIMB, proc { |move, pokemon|
  if !pbHiddenMoveAnimation(pokemon)
    pbMessage(_INTL("{1} used {2}!", pokemon.name, GameData::Move.get(move).name))
  end
  pbStartClimb
  next true
})
