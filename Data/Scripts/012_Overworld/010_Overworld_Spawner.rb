#===============================================================================
# Overworld Pokémon (the spawner)
#
# Wild Pokémon appear on the map near the player (from the map's encounter
# table, in PBS/encounters.txt), wander, notice the player and react, and
# disappear again after a while. Touching one starts a wild battle; balls can be
# thrown at them. A map spawns Pokémon when it has the map flag
# Settings::SPAWN_MAP_FLAG ("WildSpawn" in PBS/map_metadata.txt: Flags =
# WildSpawn).
#
# The settings are in 002_OverworldSpawnSettings.rb. The one instance of this
# class is $PokemonSpawner (like $PokemonEncounters), and it is saved with the
# game. The Pokémon on the map are ordinary events (named "OverworldSpawn") made
# while the map is open.
#===============================================================================
class PokemonSpawner
  Spawn = Struct.new(:event, :pkmn, :enc_type, :kind, :origin_x, :origin_y,
                     :born, :last_contact, :state, :state_until, :next_move,
                     :next_notice, :fade_start, :gone_at, :dex_checked, :noticed,
                     :look, :role, :family_id, :graphic, :despawn_after)

  # What a disguised Pokémon (Ditto...) shows and acts like
  Look = Struct.new(:species, :form, :types)

  # What a spawned Pokémon is told when it is changed (see apply_modifiers)
  ModifyInfo = Struct.new(:role, :leader, :family_size, :enc_type, :kind, :look, :map_id) do
    def leader?;    return role == :leader;   end
    def member?;    return role == :member;   end
    def single?;    return role == :single;   end
    def family?;    return family_size.to_i > 0; end
    def disguised?; return !look.nil?;        end
  end

  attr_reader   :spawns, :clock, :world_time, :stored
  attr_accessor :next_spawn_at

  def initialize
    @spawns = {}          # event id => Spawn
    @map_id = nil
    @clock = 0.0          # seconds of play on this map (doesn't run in menus)
    @world_time = 0.0     # seconds of play on any map (it is what Pokémon away from you age by)
    @last_uptime = nil
    @next_spawn_at = 0.0
    @player_last_moved = 0.0
    @next_id = 20_000
    @stored = {}          # map id => { :spawns => [record, ...], :wait => seconds }
    @map_flagged = false
    @next_family = 0
    @events_obj = nil
    @updating = false
    @alerting = false
    reset
  end


#===============================================================================
# The events that stand for the Pokémon
#===============================================================================

  def reset(map_id = nil)
    @spawns = {}
    @map_id = map_id
    @clock = 0.0
    @last_uptime = nil
    @player_last_moved = 0.0
    @next_spawn_at = rand_between(Settings::SPAWN_FIRST_DELAY)
  end

  def rand_between(range)
    return range[0] + (rand * (range[1] - range[0]))
  end

  # Advances the clock by the time since the last frame (never more than 0.1 s,
  # so a long menu or battle doesn't use up the timers).
  def tick
    now = System.uptime
    dt = @last_uptime ? [[now - @last_uptime, 0.0].max, 0.1].min : 0.0
    @last_uptime = now
    @clock += dt
    @world_time += dt
    return dt
  end

  # Spawns that count towards the map's maximum (family members don't)
  def active_count
    return @spawns.values.count { |s| s.state != :gone && s.role != :member }
  end

  def total_count
    return @spawns.values.count { |s| s.state != :gone }
  end

  def family_of(family_id)
    return [] if !family_id
    return @spawns.values.select { |s| s.family_id == family_id && s.state != :gone }
  end

  # What decides how a spawn behaves: what it looks like, or else itself
  def profile(s)
    return s.look || s.pkmn
  end

  def spawn_for(event_id)
    return @spawns[event_id]
  end

  def next_event_id
    ids = $game_map.events.keys
    @next_id += 1 while ids.include?(@next_id)
    id = @next_id
    @next_id += 1
    return id
  end

  #---------------------------------------------------------------------------
  # Making and removing the event
  #---------------------------------------------------------------------------
  def create_event(x, y, graphic, direction, speed = nil, spriteset = nil)
    id = next_event_id
    rpg = RPG::Event.new(x, y)
    rpg.id = id
    rpg.name = "OverworldSpawn"
    page = rpg.pages[0]
    page.graphic.character_name = graphic.to_s
    page.graphic.direction = direction
    page.trigger = 1   # player touch
    page.move_type = 0
    page.move_speed = speed || Settings::SPAWN_MOVEMENT_DEFAULT[:speed]
    page.move_frequency = 3
    page.walk_anime = true
    page.step_anime = false
    page.direction_fix = false
    page.through = false
    page.list = [
      RPG::EventCommand.new(355, 0, ["$PokemonSpawner.contact(@event_id)"]),
      RPG::EventCommand.new(0, 0, [])
    ]
    ev = Game_Event.new($game_map.map_id, rpg, $game_map)
    ev.ow_spawned = true
    $game_map.events[id] = ev
    spriteset ||= current_spriteset
    spriteset.add_spawn_sprite(ev) if spriteset
    return ev
  end

  def current_spriteset
    return nil if !$scene.is_a?(Scene_Map)
    return $scene.spriteset
  end

  # Hides the event now; takes it out of the map a little later (not while an
  # event, like the battle that was started by touching it, is still running).
  def remove(spawn, fade = false)
    return if spawn.state == :gone
    spawn.event.ow_pokemon = nil
    if fade
      spawn.state = :fading
      spawn.fade_start = @clock
    else
      spawn.event.erase
      spawn.state = :gone
      spawn.gone_at = @clock
    end
  end

  def sweep_gone
    @spawns.delete_if do |id, s|
      next false if s.state != :gone
      next false if pbMapInterpreterRunning? && s.gone_at && @clock - s.gone_at < 30.0
      sp = current_spriteset
      sp.remove_spawn_sprite(s.event) if sp
      $game_map.events.delete(id)
      true
    end
  end

  # Spawned events found on the map that this run doesn't know about (a saved
  # game was loaded): they are removed.
  def purge_orphans(spriteset = nil)
    return if !$game_map
    $game_map.events.keys.each do |id|
      ev = $game_map.events[id]
      next if !ev.ow_spawned || @spawns[id]
      ev.erase
      spriteset&.remove_spawn_sprite(ev)
      $game_map.events.delete(id)
    end
  end

  # Water Pokémon stay on water, the others stay on land, nobody goes over a
  # ledge. `land_check` is the usual passability check of the event.
  def step_allowed?(event, x, y, dir, strict)
    nx = x + ((dir == 6) ? 1 : (dir == 4) ? -1 : 0)
    ny = y + ((dir == 2) ? 1 : (dir == 8) ? -1 : 0)
    return false if !event.map.valid?(nx, ny)
    spawn = @spawns[event.id]
    kind = spawn ? spawn.kind : :land
    tag = event.map.terrain_tag(nx, ny)
    return false if tag.ledge
    if kind == :water
      return false if !tag.can_surf_freely
      return false if $game_player.x == nx && $game_player.y == ny
      blocked = event.map.events.values.any? do |e|
        !e.equal?(event) && !e.through && e.at_coordinate?(nx, ny) && e.character_name != ""
      end
      return !blocked
    end
    return false if tag.can_surf
    return false if Settings::SPAWN_LAND_STAYS_IN_ENCOUNTER_TILES && kind == :land && !tag.wild_encounters
    return yield
  end

#===============================================================================
# When and what appears
#===============================================================================

  #---------------------------------------------------------------------------
  # Can anything appear right now?
  #---------------------------------------------------------------------------
  def spawning_here?
    return false if !$game_map || !$PokemonGlobal || !$player
    meta = $game_map.metadata
    return false if !meta || !meta.has_flag?(Settings::SPAWN_MAP_FLAG)
    return false if $game_system.encounter_disabled
    return false if pbInSafari? || pbInBugContest?
    return false if !$PokemonEncounters
    return true
  end

  # How many Pokémon this map holds at most (family members not counted):
  # by its size, or the MAP_MAX exception.
  def max_spawns(map = $game_map)
    return 0 if !map
    return Settings::SPAWN_MAP_MAX[map.map_id] if Settings::SPAWN_MAP_MAX[map.map_id]
    n = ((map.width * map.height) / Settings::SPAWN_TILES_PER.to_f).round
    return n.clamp(Settings::SPAWN_MIN, Settings::SPAWN_MAX)
  end

  def player_busy?
    return true if $game_temp.in_menu || $game_temp.in_battle || $game_temp.message_window_showing
    return true if pbMapInterpreterRunning? || $game_temp.player_transferring
    return false
  end

  #---------------------------------------------------------------------------
  # Abilities and items that change how often Pokémon appear. The same ones as
  # for stepping in grass (see PokemonEncounters#encounter_triggered?).
  # Above 1 = sooner, below 1 = later.
  #---------------------------------------------------------------------------
  def spawn_rate
    rate = 1.0
    if $PokemonMap
      if $PokemonMap.lower_encounter_rate
        rate *= 0.5
      elsif $PokemonMap.higher_encounter_rate
        rate *= 1.5
      end
    end
    first = $player.first_pokemon
    if first
      case first.item_id
      when :CLEANSETAG, :PUREINCENSE
        rate *= 2.0 / 3
      else   # (an item that applies makes the ability not count, as in grass)
        case first.ability_id
        when :STENCH, :WHITESMOKE, :QUICKFEET
          rate *= 0.5
        when :INFILTRATOR
          rate *= 0.5 if Settings::MORE_ABILITIES_AFFECT_WILD_ENCOUNTERS
        when :SNOWCLOAK
          rate *= 0.5 if weather_category == :Hail
        when :SANDVEIL
          rate *= 0.5 if weather_category == :Sandstorm
        when :ILLUMINATE, :ARENATRAP, :NOGUARD
          rate *= 2.0
        end
      end
    end
    return [rate, 0.05].max
  end

  def weather_category
    return GameData::Weather.get($game_screen.weather_type).category
  rescue StandardError
    return nil
  end

  # Seconds to wait after a spawn until the next one: the fixed minimum, plus
  # the random extra, divided by the spawn rate.
  def next_wait
    extra = rand_between(Settings::SPAWN_EXTRA_INTERVAL) / spawn_rate
    return Settings::SPAWN_MIN_INTERVAL + extra
  end

  #---------------------------------------------------------------------------
  # Called every frame
  #---------------------------------------------------------------------------
  # With SPAWN_DEBUG: says in the console why nothing appears
  def debug_say(text)
    return if !Settings::SPAWN_DEBUG
    return if @last_debug == text && @clock < @debug_until.to_f
    @last_debug = text
    @debug_until = @clock + 10.0
    Console.echo_li("[Spawner] #{text}")
  end

  def debug_why_not_here
    meta = $game_map.metadata
    return "map #{$game_map.map_id} has no map metadata (add it to PBS/map_metadata.txt)" if !meta
    return "map #{$game_map.map_id} has no flag #{Settings::SPAWN_MAP_FLAG} (flags: #{meta.flags.inspect}); recompile PBS after editing map_metadata.txt" if !meta.has_flag?(Settings::SPAWN_MAP_FLAG)
    return "encounters are disabled ($game_system.encounter_disabled)" if $game_system.encounter_disabled
    return "in the Safari Zone or a Bug Contest" if pbInSafari? || pbInBugContest?
    return "no $PokemonEncounters"
  end

  def update_spawning
    if !spawning_here?
      debug_say(debug_why_not_here) if $game_map
      return
    end
    debug_say("spawning on map #{$game_map.map_id}: max #{max_spawns}, next in #{[@next_spawn_at - @clock, 0].max.round(1)}s") if @clock < @next_spawn_at
    return if @clock < @next_spawn_at
    return if player_busy?
    @next_spawn_at = @clock + 2.0   # (try again soon if nothing could be placed)
    if active_count >= max_spawns
      return if !recycle_far_spawn   # full, and nothing is far enough away
    end
    made = 0
    want = burst_size
    before = active_count
    # (a placement can fail, e.g. no free grass tile in range: try a few more times)
    attempts = want + 3
    while made < want && attempts > 0 && active_count < max_spawns
      attempts -= 1
      made += 1 if try_spawn(made == 0)
    end
    if Settings::SPAWN_DEBUG
      Console.echo_li("[Spawner] map #{$game_map.map_id} (#{$game_map.width}x#{$game_map.height}): " +
                      "max #{max_spawns}, had #{before}, burst of #{want}, placed #{made}")
    end
    @next_spawn_at = @clock + next_wait if made > 0
  end

  def rand_count(range)
    return range.to_i if !range.respond_to?(:first) && !range.is_a?(Array)
    lo = range.is_a?(Array) ? range[0] : range.first
    hi = range.is_a?(Array) ? range[1] : range.last
    return lo + rand(hi - lo + 1)
  end

  # How many to place at once: a burst fills an empty map or a nearly empty one
  # faster. Never more than there is room for.
  def burst_size
    n = active_count
    room = max_spawns - n
    size = 1
    if n == 0
      size = rand_count(Settings::SPAWN_BURST_EMPTY)
    elsif n < max_spawns / 3.0
      size = rand_count(Settings::SPAWN_BURST_FEW)
    end
    return size.clamp(1, [room, 1].max)
  end

  # The map is full: the Pokémon furthest from the player, if it is further than
  # RECYCLE_DISTANCE, goes (with its family) to make room near the player.
  def recycle_far_spawn
    return false if !Settings::SPAWN_RECYCLE_DISTANCE
    far = @spawns.values.select { |s| s.state != :gone && s.role != :member && s.state != :captured }
    far = far.max_by { |s| distance_to_player(s.event) }
    return false if !far || distance_to_player(far.event) <= Settings::SPAWN_RECYCLE_DISTANCE
    family_of(far.family_id).each { |m| remove(m) } if far.family_id
    remove(far)
    return true
  end

  #---------------------------------------------------------------------------
  # Choosing a place, and a Pokémon for it. Returns the leader's Spawn, or nil.
  #---------------------------------------------------------------------------
  def try_spawn(cry = true)
    why = Hash.new(0)
    Settings::SPAWN_TRIES.times do
      x, y = random_tile
      (why[:bad_tile] += 1; next) if !x
      enc_type, kind = encounter_type_for_tile(x, y)
      (why[:tile_has_no_encounter_type] += 1; next) if !enc_type
      pkmn = pick_pokemon(enc_type)
      (why[:no_pokemon_picked] += 1; next) if !pkmn
      mode = sprite_mode(kind)
      look = disguise_for(pkmn, enc_type, mode)
      graphic = look ? sprite_for_species(look.species, look.form, false, false, mode) : sprite_for(pkmn, mode)
      if !graphic && Settings::SPAWN_REQUIRE_SPRITE
        why["no_sprite_for_#{pkmn.species}"] += 1
        next
      end
      members = build_family(pkmn, enc_type, kind, x, y)
      info = ModifyInfo.new(members.empty? ? :single : :leader, nil, members.length, enc_type, kind, look,
                            $game_map.map_id)
      apply_modifiers(pkmn, info)
      members.each do |m|
        apply_modifiers(m[:pkmn], ModifyInfo.new(:member, pkmn, members.length, enc_type, kind, m[:look],
                                                $game_map.map_id))
      end
      leader = place(pkmn, enc_type, kind, x, y, graphic, look: look,
                     role: members.empty? ? :single : :leader, cry: cry)
      if !members.empty?
        leader.family_id = new_family_id
        members.each do |m|
          sp = place(m[:pkmn], enc_type, kind, m[:x], m[:y], m[:graphic], look: m[:look],
                     role: :member, family_id: leader.family_id, cry: false)
        end
      end
      return leader
    end
    debug_say("could not place anything in #{Settings::SPAWN_TRIES} tries: #{why.inspect}")
    return nil
  end

  def random_tile
    dist = Settings::SPAWN_MIN_DISTANCE + rand(Settings::SPAWN_MAX_DISTANCE - Settings::SPAWN_MIN_DISTANCE + 1)
    angle = rand * Math::PI * 2
    x = $game_player.x + (Math.cos(angle) * dist).round
    y = $game_player.y + (Math.sin(angle) * dist).round
    return nil if !$game_map.valid?(x, y)
    return nil if (x - $game_player.x).abs + (y - $game_player.y).abs < Settings::SPAWN_MIN_DISTANCE
    return nil if Settings::SPAWN_OFFSCREEN_ONLY && on_screen?(x, y)
    return nil if $game_map.events.values.any? { |e| e.at_coordinate?(x, y) && !e.through && e.character_name != "" }
    return [x, y]
  end

  def on_screen?(x, y)
    tx = x * Game_Map::TILE_WIDTH - ($game_map.display_x / Game_Map::X_SUBPIXELS)
    ty = y * Game_Map::TILE_HEIGHT - ($game_map.display_y / Game_Map::Y_SUBPIXELS)
    return tx > -Game_Map::TILE_WIDTH && ty > -Game_Map::TILE_HEIGHT &&
           tx < Graphics.width && ty < Graphics.height
  end

  # [encounter type, :land/:water/:cave] for what is at a tile, or nil.
  def encounter_type_for_tile(x, y)
    tag = $game_map.terrain_tag(x, y)
    return nil if tag.ledge
    enc = $PokemonEncounters
    time = pbGetTimeNow
    if tag.can_surf_freely
      type = enc.find_valid_encounter_type_for_time(tag.wild_encounters || :Water, time)
      return type ? [type, :water] : nil
    end
    return nil if tag.can_surf || !walkable_tile?(x, y)
    if tag.wild_encounters
      type = enc.find_valid_encounter_type_for_time(tag.wild_encounters, time)
      return [type, :land] if type
    end
    if enc.has_cave_encounters?
      type = enc.find_valid_encounter_type_for_time(:Cave, time)
      return [type, :cave] if type
    end
    return nil
  end

  def walkable_tile?(x, y)
    return [2, 4, 6, 8].any? { |d| $game_map.passable?(x, y, d) }
  end

  # Chooses from the map's encounter table (abilities like Static, the Black/
  # White Flute, Repel, Intimidate... work like they do in grass). Returns a
  # Pokémon, or nil.
  def pick_pokemon(enc_type)
    3.times do |attempt|
      enc = $PokemonEncounters.choose_wild_pokemon(enc_type)
      next if !enc
      # (:on_wild_species_chosen is for stepping into grass: Poké Radar chains and
      # roaming Pokémon use it, so it isn't triggered here)
      repel = ($PokemonGlobal.repel.to_i > 0)
      next if !$PokemonEncounters.allow_encounter?(enc, repel)
      if Settings::SPAWN_AVOID_DUPLICATES && attempt < 2
        next if @spawns.values.any? { |s| s.state != :gone && s.role != :member && s.pkmn && s.pkmn.species == enc[0] }
      end
      return pbGenerateWildPokemon(enc[0], enc[1])
    end
    return nil
  end

  # The character sheet of a Pokémon (without the Graphics/Characters/ part),
  # or the fallback, or nil.
  def sprite_for(pkmn, mode = :land)
    return sprite_for_species(pkmn.species, pkmn.form, pkmn.female?, pkmn.shiny?, mode)
  end

  # Which sprite folders apply: :dive on an underwater map, :swim on a water
  # tile, else :land.
  def underwater_map?
    return true if Settings::SPAWN_UNDERWATER_MAPS.include?($game_map.map_id)
    return true if $PokemonGlobal && $PokemonGlobal.diving
    return $game_map.metadata && $game_map.metadata.battle_environment == :Underwater
  end

  def sprite_mode(kind)
    return :dive if underwater_map?
    return :swim if kind == :water
    return :land
  end

  def sprite_for_species(species, form, female, shiny, mode = :land)
    sp = species.to_s
    forms = []
    forms.push("#{sp}_#{form}") if form.to_i > 0
    forms.push(sp)
    names = []
    modes = [mode]
    modes.push(:land) if Settings::SPAWN_SPRITE_FALLBACK && mode != :land
    folders = []
    modes.each do |m|
      pair = Settings::SPAWN_SPRITE_FOLDERS[m] || Settings::SPAWN_SPRITE_FOLDERS[:land]
      folders.push(pair[1]) if shiny
      folders.push(pair[0])
    end
    folders.each do |folder|
      next if !folder
      forms.each do |f|
        names.push("#{folder}#{f}_female") if female
        names.push("#{folder}#{f}")
      end
    end
    names.each do |name|
      return name if pbResolveBitmap("Graphics/Characters/" + name)
    end
    return Settings::SPAWN_FALLBACK_SPRITE
  end

  #---------------------------------------------------------------------------
  # Pokémon that look like another species (Ditto, Zorua...)
  #---------------------------------------------------------------------------
  # A Look (species, form, types) or nil.
  def disguise_for(pkmn, enc_type, mode = :land)
    rule = lookup_species_table(Settings::SPAWN_DISGUISES, pkmn)
    return nil if !rule
    choice = nil
    case rule
    when :map   then choice = disguise_from_map(pkmn, enc_type, mode)
    when :party then choice = disguise_from_party(pkmn)
    when Array  then choice = rule.sample
    when Symbol then choice = rule
    end
    return nil if !choice
    species, form = choice.is_a?(Array) ? choice : [choice, 0]
    data = GameData::Species.get_species_form(species, form.to_i)
    return nil if !data
    return nil if !sprite_for_species(data.species, data.form, false, false, mode) && Settings::SPAWN_REQUIRE_SPRITE
    return Look.new(data.species, data.form, data.types)
  end

  def disguise_from_map(pkmn, enc_type, mode = :land)
    8.times do
      enc = $PokemonEncounters.choose_wild_pokemon(enc_type)
      next if !enc
      sp = enc[0]
      next if sp == pkmn.species || Settings::SPAWN_DISGUISES.key?(sp)
      next if !sprite_for_species(sp, 0, false, false, mode) && Settings::SPAWN_REQUIRE_SPRITE
      return sp
    end
    return nil
  end

  def disguise_from_party(pkmn)
    mon = $player.party.reverse.find { |p| p && !p.egg? && !p.fainted? && p.species != pkmn.species }
    return nil if !mon
    return [mon.species, mon.form]
  end

  # table[[species, form]], else table[species]
  def lookup_species_table(table, pkmn_or_look)
    form = pkmn_or_look.respond_to?(:form) ? pkmn_or_look.form.to_i : 0
    v = table[[pkmn_or_look.species, form]]
    return v if !v.nil?
    return table[pkmn_or_look.species]
  end

  #---------------------------------------------------------------------------
  # Family groups
  #---------------------------------------------------------------------------
  # [{ :pkmn, :x, :y, :graphic, :look }, ...] for the members that fit around a
  # leader at x, y (empty if the species has no family, or the chance failed).
  def build_family(leader, enc_type, kind, x, y)
    fam = lookup_species_table(Settings::SPAWN_FAMILIES, leader)
    return [] if !fam || !fam[:members]
    return [] if rand(100) >= (fam[:chance] || 100)
    radius = fam[:radius] || 3
    taken = [[x, y]]
    ret = []
    fam[:members].each do |spec|
      count = rand_count(spec[:count] || 1)
      count.times do
        tile = member_tile(x, y, radius, kind, taken)
        break if !tile
        level = member_level(leader, spec[:level])
        mon = pbGenerateWildPokemon(spec[:species], level)
        next if !mon
        mode = sprite_mode(kind)
        look = disguise_for(mon, enc_type, mode)
        graphic = look ? sprite_for_species(look.species, look.form, false, false, mode) : sprite_for(mon, mode)
        next if !graphic && Settings::SPAWN_REQUIRE_SPRITE
        taken.push(tile)
        ret.push({ :pkmn => mon, :x => tile[0], :y => tile[1], :graphic => graphic, :look => look })
      end
    end
    return ret
  end

  def member_level(leader, spec)
    return leader.level if !spec
    return [[rand_count(spec), 1].max, 100].min if spec.is_a?(Integer)
    lo = spec.is_a?(Array) ? spec[0] : spec.first
    hi = spec.is_a?(Array) ? spec[1] : spec.last
    lvl = leader.level + lo + rand(hi - lo + 1)
    return lvl.clamp(1, GameData::GrowthRate.max_level)
  end

  # A free tile of the same kind of ground within radius of the leader
  def member_tile(x, y, radius, kind, taken)
    candidates = []
    (x - radius..x + radius).each do |tx|
      (y - radius..y + radius).each do |ty|
        next if taken.include?([tx, ty])
        next if !$game_map.valid?(tx, ty)
        next if (tx - $game_player.x).abs + (ty - $game_player.y).abs < 2
        next if $game_map.events.values.any? { |e| e.at_coordinate?(tx, ty) && !e.through && e.character_name != "" }
        enc_type, k = encounter_type_for_tile(tx, ty)
        next if !enc_type || k != kind
        candidates.push([tx, ty])
      end
    end
    return candidates.sample
  end

  #---------------------------------------------------------------------------
  def place(pkmn, enc_type, kind, x, y, graphic, look: nil, role: :single, family_id: nil, cry: true,
            despawn_after: nil)
    direction = [2, 4, 6, 8].sample
    mv = movement_for(look || pkmn)
    ev = create_event(x, y, graphic || "", direction, mv[:speed])
    ev.ow_pokemon = pkmn
    ev.turn_generic(direction) if ev.respond_to?(:turn_generic)
    next_move = (mv[:radius] <= 0) ? Float::INFINITY : @clock + rand_between(mv[:delay])
    spawn = Spawn.new(ev, pkmn, enc_type, kind, x, y, @clock, @clock, :idle, nil,
                      next_move,
                      @clock + rand_between([0.5, Settings::SPAWN_NOTICE_INTERVAL + 0.5]), nil, nil, false, false,
                      look, role, family_id, graphic, despawn_after || roll_despawn_time(pkmn))
    @spawns[ev.id] = spawn
    play_spawn_cry(pkmn, x, y, look) if cry || (pkmn.shiny? && !(look && Settings::SPAWN_DISGUISE_HIDES_SHINY))
    return spawn
  end

  # Seconds without contact until this Pokémon goes: a roll from DESPAWN_TIME,
  # longer for a shiny one (Float::INFINITY: never).
  def roll_despawn_time(pkmn)
    t = Settings::SPAWN_DESPAWN_TIME
    t = rand_between(t) if t.is_a?(Array)
    if pkmn.shiny?
      return Float::INFINITY if !Settings::SPAWN_SHINY_DESPAWN_MULT
      t *= Settings::SPAWN_SHINY_DESPAWN_MULT
    end
    return t.to_f
  end

  # How this Pokémon (or what it looks like) moves: the defaults with what
  # MOVEMENT_SPECIES says about its species and form.
  def movement_for(prof)
    m = Settings::SPAWN_MOVEMENT_DEFAULT.dup
    over = lookup_species_table(Settings::SPAWN_MOVEMENT_SPECIES, prof)
    m.merge!(over) if over
    return m
  end

  def play_spawn_cry(pkmn, x, y, look = nil)
    return if !Settings::SPAWN_CRY_ON_SPAWN
    dist = Math.sqrt(((x - $game_player.x)**2) + ((y - $game_player.y)**2))
    far = [Settings::SPAWN_MAX_DISTANCE + 4, 1].max
    volume = (Settings::SPAWN_CRY_VOLUME * (1.0 - (dist / far))).round.clamp(Settings::SPAWN_CRY_MIN_VOLUME, Settings::SPAWN_CRY_VOLUME)
    if pkmn.shiny? && Settings::SPAWN_SHINY_SE && !(look && Settings::SPAWN_DISGUISE_HIDES_SHINY)
      begin
        pbSEPlay(Settings::SPAWN_SHINY_SE, volume)
      rescue StandardError
        nil   # (no such sound: nothing plays)
      end
    elsif look
      GameData::Species.play_cry_from_species(look.species, look.form, volume)
    else
      GameData::Species.play_cry_from_pokemon(pkmn, volume)
    end
  end

#===============================================================================
# What a Pokémon does: wander, notice, react, leave
#===============================================================================

  #---------------------------------------------------------------------------
  # Every frame, for every Pokémon on the map
  #---------------------------------------------------------------------------
  def update_spawn(s)
    ev = s.event
    case s.state
    when :gone
      return
    when :fading
      return update_fade(s)
    end
    if s.state == :captured
      s.last_contact = @clock
      release(s) if @clock >= s.state_until   # (the ball is gone: don't stay hidden)
      return
    end
    register_if_unseen(s)
    # Contact with the player: close by, or a ball hit it
    s.last_contact = @clock if distance_to_player(ev) <= Settings::SPAWN_INTERACT_DISTANCE
    return if despawn_if_due(s)
    return if ev.moving? || ev.jumping? || ev.move_route_forcing
    case s.state
    when :idle
      notice_check(s)
      wander(s) if s.state == :idle
    when :approach
      update_approach(s)
    when :flee
      update_flee(s)
    end
  end

  # A Pokémon within noticing distance is seen: its species is entered in the
  # Pokédex if it wasn't there.
  def register_if_unseen(s)
    return if s.dex_checked
    return if distance_to_player(s.event) > Settings::SPAWN_NOTICE_RANGE
    s.dex_checked = true
    dex = $player.pokedex
    if s.look   # a disguised Pokémon is seen as what it looks like
      dex.register(s.look.species, 0, s.look.form) if !dex.seen?(s.look.species)
    else
      dex.register(s.pkmn) if !dex.seen?(s.pkmn.species)
    end
  end

  def distance_to_player(ev)
    return Math.sqrt(((ev.x - $game_player.x)**2) + ((ev.y - $game_player.y)**2))
  end

  #---------------------------------------------------------------------------
  # Leaving: nobody came near for its despawn time (a roll from DESPAWN_TIME)
  #---------------------------------------------------------------------------
  def despawn_if_due(s)
    return false if @clock - s.last_contact < s.despawn_after
    remove(s, true)
    return true
  end

  def update_fade(s)
    t = (@clock - s.fade_start) / Settings::SPAWN_FADE_TIME
    if t >= 1.0
      s.event.opacity = 0
      s.event.erase
      s.state = :gone
      s.gone_at = @clock
    else
      s.event.opacity = (255 * (1.0 - t)).round
    end
  end

  #---------------------------------------------------------------------------
  # Walking about near where it appeared
  #---------------------------------------------------------------------------
  def wander(s)
    mv = movement_for(profile(s))
    return if mv[:radius] <= 0   # stands still
    return if @clock < s.next_move
    ev = s.event
    s.next_move = @clock + rand_between(mv[:delay])
    ev.move_speed = mv[:speed]
    dirs = [2, 4, 6, 8].shuffle
    dirs.each do |dir|
      nx = ev.x + ((dir == 6) ? 1 : (dir == 4) ? -1 : 0)
      ny = ev.y + ((dir == 2) ? 1 : (dir == 8) ? -1 : 0)
      next if (nx - s.origin_x).abs > mv[:radius] || (ny - s.origin_y).abs > mv[:radius]
      next if !ev.can_move_in_direction?(dir)
      step(ev, dir)
      return
    end
    ev.turn_generic(dirs[0])   # nowhere to go: just turns
  end

  def step(ev, dir)
    case dir
    when 2 then ev.move_down
    when 4 then ev.move_left
    when 6 then ev.move_right
    when 8 then ev.move_up
    end
  end

  #---------------------------------------------------------------------------
  # Noticing the player
  #---------------------------------------------------------------------------
  def notice_check(s)
    return if pbSoaring?   # (nothing sees a player that is high in the air)
    return if @clock < s.next_notice
    s.next_notice = @clock + Settings::SPAWN_NOTICE_INTERVAL
    chance = notice_chance(s.event)
    return if chance <= 0
    if rand < chance
      react(s)
    end
  end

  # Chance (0-1) that a Pokémon notices the player on one check.
  def notice_chance(ev)
    dist = distance_to_player(ev)
    return 0.0 if dist > Settings::SPAWN_NOTICE_RANGE
    span = [Settings::SPAWN_NOTICE_RANGE - Settings::SPAWN_NOTICE_NEAR, 1].max
    f = ((dist - Settings::SPAWN_NOTICE_NEAR) / span.to_f).clamp(0.0, 1.0)
    chance = Settings::SPAWN_NOTICE_CHANCE_NEAR + (Settings::SPAWN_NOTICE_CHANCE_FAR - Settings::SPAWN_NOTICE_CHANCE_NEAR) * f
    sp = ev.respond_to?(:id) ? @spawns[ev.id] : nil
    chance *= notice_sensitivity(sp ? profile(sp) : (ev.respond_to?(:ow_pokemon) ? ev.ow_pokemon : nil))
    chance *= Settings::SPAWN_STILL_MULT if player_still?
    chance *= Settings::SPAWN_SNEAK_MULT if $game_player.respond_to?(:sneaking?) && $game_player.sneaking?
    chance *= Settings::SPAWN_RUN_MULT if running?
    chance *= Settings::SPAWN_VEHICLE_MULT if vehicle?
    chance *= Settings::SPAWN_BEHIND_MULT if player_behind?(ev)
    return chance.clamp(0.0, 1.0)
  end

  def notice_sensitivity(pkmn)
    return 1.0 if !pkmn
    m = lookup_species_table(Settings::SPAWN_NOTICE_SPECIES, pkmn)
    return m if m
    pkmn.types.each { |t| return Settings::SPAWN_NOTICE_TYPES[t] if Settings::SPAWN_NOTICE_TYPES[t] }
    return 1.0
  end

  def player_still?
    return !$game_player.moving? && (@clock - @player_last_moved) >= Settings::SPAWN_STILL_DELAY
  end

  def running?
    return false if !$game_player.moving?
    return $game_player.respond_to?(:can_run?) && $game_player.can_run? &&
           !($game_player.respond_to?(:sneaking?) && $game_player.sneaking?)
  end

  def vehicle?
    return true if $PokemonGlobal.bicycle
    return pbRideMovesPlayer?
  end

  # The player is on the side the Pokémon looks away from.
  def player_behind?(ev)
    dx = $game_player.x - ev.x
    dy = $game_player.y - ev.y
    case ev.direction
    when 2 then return dy < 0 && dy.abs >= dx.abs
    when 8 then return dy > 0 && dy.abs >= dx.abs
    when 4 then return dx > 0 && dx.abs >= dy.abs
    when 6 then return dx < 0 && dx.abs >= dy.abs
    end
    return false
  end

  #---------------------------------------------------------------------------
  # The reaction table
  #---------------------------------------------------------------------------
  def reaction_weights(pkmn)
    w = lookup_species_table(Settings::SPAWN_REACTION_SPECIES, pkmn)
    return w if w
    pkmn.types.each do |t|
      return Settings::SPAWN_REACTION_TYPES[t] if Settings::SPAWN_REACTION_TYPES[t]
    end
    return Settings::SPAWN_REACTION_DEFAULT
  end

  def choose_reaction(pkmn)
    weights = reaction_weights(pkmn)
    total = weights.values.sum
    return :ignore if total <= 0
    roll = rand * total
    weights.each do |reaction, weight|
      roll -= weight
      return reaction if roll < 0
    end
    return :ignore
  end

  def react(s, forced = nil)
    s.last_contact = @clock
    s.noticed = true   # (it knows about the player from now on, whatever it does)
    ev = s.event
    mv = movement_for(profile(s))
    reaction = forced || choose_reaction(profile(s))
    reaction = :ignore if mv[:radius] <= 0 && (reaction == :approach || reaction == :flee)
    case reaction
    when :approach
      s.state = :approach
      s.state_until = @clock + Settings::SPAWN_APPROACH_TIME
      ev.move_speed = mv[:approach_speed]
      ev.turn_toward_player
    when :flee
      s.state = :flee
      s.state_until = @clock + Settings::SPAWN_FLEE_TIME
      ev.move_speed = mv[:flee_speed]
      ev.turn_away_from_player
    when :vanish
      remove(s, true)
    else
      s.next_notice = @clock + Settings::SPAWN_NOTICE_COOLDOWN
      ev.turn_toward_player if rand < 0.5 && mv[:radius] > 0
    end
    alert_family(s) if Settings::SPAWN_FAMILY_ALERT && s.family_id && !@alerting
    return reaction
  end

  # One of a family noticed the player: the others do too (each with its own
  # reaction).
  def alert_family(s)
    @alerting = true
    family_of(s.family_id).each do |m|
      next if m.equal?(s) || m.state != :idle || m.noticed
      react(m)
    end
  ensure
    @alerting = false
  end

  def update_approach(s)
    if @clock >= s.state_until
      s.state = :idle
      s.next_notice = @clock + Settings::SPAWN_NOTICE_COOLDOWN
      return
    end
    s.event.move_toward_player   # (walking into the player starts the battle)
  end

  def update_flee(s)
    if @clock >= s.state_until
      if rand(100) < Settings::SPAWN_FLEE_VANISH_CHANCE
        remove(s, true)
      else
        s.state = :idle
        s.next_notice = @clock + Settings::SPAWN_NOTICE_COOLDOWN
      end
      return
    end
    s.event.move_away_from_player
  end

#===============================================================================
# Frame update, touching, catching, map changes
#===============================================================================

  # Every frame (on the map).
  def update
    return if @updating
    @updating = true
    begin
      update_map_change
      return if !$game_map || !$scene.is_a?(Scene_Map)
      return if $game_temp.in_menu
      tick
      @player_last_moved = @clock if $game_player.moving?
      @map_flagged = !!$game_map.metadata&.has_flag?(Settings::SPAWN_MAP_FLAG)
      @spawns.values.each { |s| update_spawn(s) } if !player_busy?
      update_spawning
      sweep_gone
    ensure
      @updating = false
    end
  end

  # A new map, or a loaded game: the Pokémon of the map that was left are put
  # away, and those of this map (if it has any) put back. (The map's events are
  # made new each time, which is how this is noticed.)
  def update_map_change(spriteset = nil)
    return if !$game_map
    return if @events_obj.equal?($game_map.events)
    store_current_map
    @events_obj = $game_map.events
    reset($game_map.map_id)
    @map_flagged = !!$game_map.metadata&.has_flag?(Settings::SPAWN_MAP_FLAG)
    sp = spriteset || current_spriteset
    purge_orphans(sp)
    restore_map(sp)
  end

  #---------------------------------------------------------------------------
  # The player walked into a Pokémon, or it walked into the player: battle.
  # (Called by the event's own script command.)
  #---------------------------------------------------------------------------
  def contact(event_id)
    return if pbSoaring?
    s = @spawns[event_id]
    return if !s || s.state == :gone || s.state == :fading
    ev = s.event
    ev.turn_toward_player
    pkmn = s.pkmn
    $game_temp.encounter_type = s.enc_type
    $game_temp.quick_battle = true if $game_temp.respond_to?(:quick_battle=)   # (Quick Battle Start, if installed)
    $game_temp.ow_disguise = s.look ? [pkmn, s.look.species, s.look.form] : nil   # (see 011_Battle_Disguise.rb)
    WildBattle.start(pkmn)   # (no can_override: that is for roamers, Poké Radar chains...)
    $game_temp.quick_battle = false if $game_temp.respond_to?(:quick_battle=)
    $game_temp.encounter_type = nil
    $game_temp.ow_disguise = nil
    $game_temp.force_single_battle = false
    remove(s)   # Won, caught, or ran away: it's gone either way
  end

  #---------------------------------------------------------------------------
  # Balls thrown at it (Overworld Actions)
  #---------------------------------------------------------------------------
  # The ball hit it: it is inside the ball (hidden, can't be touched) while the
  # ball shakes.
  def ball_hit(event)
    s = @spawns[event.id]
    return if !s || s.state != :idle && s.state != :approach && s.state != :flee
    s.state = :captured
    s.state_until = @clock + Settings::SPAWN_CAPTURE_TIMEOUT
    s.last_contact = @clock
    s.event.opacity = 0
    s.event.through = true
  end

  def release(s)
    s.event.opacity = 255
    s.event.through = false
    s.state = :idle
    s.next_notice = @clock + Settings::SPAWN_NOTICE_COOLDOWN
  end

  def ball_escaped(event)
    s = @spawns[event.id]
    return if !s || s.state == :gone
    s.last_contact = @clock
    release(s) if s.state == :captured
    # A Pokémon that broke out of a ball always reacts to you
    react(s, choose_reaction(profile(s))) if s.state == :idle
  end

  def ball_caught(event)
    s = @spawns[event.id]
    return if !s
    remove(s)
  end

#===============================================================================
# Pokémon stay where they are: leaving a map, coming back, the saved game
#===============================================================================

  def new_family_id
    @next_family += 1
    return @next_family
  end

  # What is needed to make a spawn again later (a Hash of plain values and the
  # Pokémon itself)
  def record_for(s)
    ev = s.event
    return {
      :pkmn => s.pkmn, :enc_type => s.enc_type, :kind => s.kind,
      :x => ev.x, :y => ev.y, :ox => s.origin_x, :oy => s.origin_y,
      :direction => ev.direction, :graphic => s.graphic,
      :look => s.look ? [s.look.species, s.look.form] : nil,
      :role => s.role, :family => s.family_id,
      :noticed => s.noticed, :dex_checked => s.dex_checked,
      :idle => [@clock - s.last_contact, 0.0].max,
      :despawn_after => s.despawn_after, :world => @world_time
    }
  end

  def map_data
    list = @spawns.values.select { |s| s.state != :gone && s.state != :fading }
    return { :spawns => list.map { |s| record_for(s) },
             :wait   => [@next_spawn_at - @clock, 0.0].max }
  end

  # The map the player is leaving
  def store_current_map
    return if !@map_id || !@map_flagged
    @stored[@map_id] = map_data
  end

  #---------------------------------------------------------------------------
  # Putting them back
  #---------------------------------------------------------------------------
  def restore_map(spriteset = nil)
    data = @stored.delete(@map_id)
    return if !data
    return if !$game_map.metadata&.has_flag?(Settings::SPAWN_MAP_FLAG)
    @next_spawn_at = @clock + data[:wait]
    data[:spawns].each { |r| restore_spawn(r, spriteset) }
  end

  def restore_spawn(r, spriteset = nil)
    x, y = free_tile_near(r[:x], r[:y])
    return nil if !x
    pkmn = r[:pkmn]
    # Its time kept running while the player was away
    idle = r[:idle].to_f + [@world_time - r[:world].to_f, 0.0].max
    limit = r[:despawn_after] || roll_despawn_time(pkmn)
    return nil if idle >= limit
    look = nil
    if r[:look]
      data = GameData::Species.get_species_form(r[:look][0], r[:look][1].to_i)
      look = Look.new(data.species, data.form, data.types) if data
    end
    mv = movement_for(look || pkmn)
    ev = create_event(x, y, r[:graphic] || "", r[:direction] || 2, mv[:speed], spriteset)
    ev.ow_pokemon = pkmn
    ev.turn_generic(r[:direction] || 2) if ev.respond_to?(:turn_generic)
    next_move = (mv[:radius] <= 0) ? Float::INFINITY : @clock + rand_between(mv[:delay])
    s = Spawn.new(ev, pkmn, r[:enc_type], r[:kind], r[:ox], r[:oy], @clock, @clock - idle,
                  :idle, nil, next_move, @clock + rand_between([0.5, Settings::SPAWN_NOTICE_INTERVAL + 0.5]),
                  nil, nil, r[:dex_checked], r[:noticed], look, r[:role] || :single, r[:family], r[:graphic], limit)
    @next_family = [@next_family, r[:family].to_i].max if r[:family]
    @spawns[ev.id] = s
    return s
  end

  # The tile itself if it is free, else the nearest free one (the player may
  # come back standing where a Pokémon stood). nil if there is none close.
  def free_tile_near(x, y)
    [0, 1, 2].each do |d|
      (-d..d).each do |dx|
        (-d..d).each do |dy|
          next if d > 0 && dx.abs != d && dy.abs != d
          tx = x + dx
          ty = y + dy
          next if !$game_map.valid?(tx, ty)
          next if $game_player.x == tx && $game_player.y == ty
          next if $game_map.events.values.any? { |e| e.at_coordinate?(tx, ty) && !e.through && e.character_name != "" }
          tag = $game_map.terrain_tag(tx, ty)
          next if tag.ledge
          return [tx, ty]
        end
      end
    end
    return nil
  end

  #---------------------------------------------------------------------------
  # The saved game
  #---------------------------------------------------------------------------
  def export_all
    maps = @stored.dup
    maps[@map_id] = map_data if @map_id && @map_flagged
    return { :maps => maps, :family => @next_family, :world => @world_time }
  end

  def import_all(data)
    data = {} if !data.is_a?(Hash)
    # Forget everything of the game that was in memory (a game was loaded, or a
    # new one started)
    @spawns = {}
    @map_id = nil
    @map_flagged = false
    @events_obj = nil
    @stored = data[:maps].is_a?(Hash) ? data[:maps] : {}
    @next_family = data[:family].to_i
    @world_time = data[:world].to_f   # (the time the game was off doesn't count)
  end

  #-----------------------------------------------------------------------------
  # Changing the Pokémon that spawn
  #-----------------------------------------------------------------------------
  # Runs on every Pokémon the spawner makes, after the Pokémon is created (and
  # its family, if it has one) and before it appears. Change it here, e.g.
  # items, moves or abilities of particular species. `info` says: info.role
  # (:single alone, :leader brought a family, :member a family member),
  # info.leader (the leader's Pokémon, for a member), info.family_size (members
  # the leader brought), info.enc_type, info.kind (:land, :water or :cave),
  # info.look (what a disguised Pokémon looks like, or nil), info.map_id; and
  # info.leader?, info.member?, info.single?, info.family?, info.disguised?.
  # The stats are recalculated afterwards. The Pokémon you change is the one
  # that is used in the battle and caught.
  def apply_modifiers(pkmn, info)
    changed = false
    # A spawned Ditto always has its hidden ability (Imposter).
    if pkmn.species == :DITTO
      give_hidden_ability(pkmn)
      changed = true
    end
    # A Bisharp that spawned with a family of Pawniard holds the Leader's Crest.
    if pkmn.species == :BISHARP && info.leader? && GameData::Item.exists?(:LEADERSCREST)
      pkmn.item = :LEADERSCREST
      changed = true
    end
    # More examples:
    #   One spawn in four of Eevee on map 5 is female and holds an Oran Berry:
    #     if pkmn.species == :EEVEE && info.map_id == 5 && rand(100) < 25
    #       pkmn.makeFemale
    #       pkmn.item = :ORANBERRY
    #       changed = true
    #     end
    #   Every Pawniard that is part of a family knows Night Slash:
    #     if pkmn.species == :PAWNIARD && info.member?
    #       pkmn.learn_move(:NIGHTSLASH)
    #       changed = true
    #     end
    pkmn.calc_stats if changed && pkmn.respond_to?(:calc_stats)
    return pkmn
  end

  # Gives the Pokémon its hidden ability, if its species has one
  def give_hidden_ability(pkmn)
    return false if !pkmn.species_data.hidden_abilities.compact.any?
    pkmn.ability_index = 2
    return true
  end
end

#===============================================================================
# The Pokémon a disguised one pretends to be in battle, at its level
#===============================================================================
def pbBattleFakePokemon(pkmn, species, form)
  fake = Pokemon.new(species, pkmn.level)
  fake.form = form.to_i if form.to_i > 0
  fake.shiny = (Settings::SPAWN_DISGUISE_HIDES_SHINY ? false : pkmn.shiny?)
  fake.calc_stats
  return fake
end

#===============================================================================
# The one instance, saved with the game
#===============================================================================
$PokemonSpawner = PokemonSpawner.new

# (No ensure_class: saves made before the spawner existed have no value, and an
# ensured class would make v22 call them corrupt.)
SaveData.register(:overworld_spawns) do
  save_value { $PokemonSpawner.export_all }
  load_value { |value| $PokemonSpawner.import_all(value) }
  new_game_value { {} }
  reset_on_new_game
end

#===============================================================================
# Hooks
#===============================================================================
EventHandlers.add(:on_frame_update, :overworld_spawner,
  proc { $PokemonSpawner.update }
)

# A new map (or a loaded game): start again, remove leftovers of a saved game
EventHandlers.add(:on_new_spriteset_map, :overworld_spawner,
  proc { |spriteset, _viewport|
    $PokemonSpawner.update_map_change(spriteset.map.equal?($game_map) ? spriteset : nil)
  }
)
