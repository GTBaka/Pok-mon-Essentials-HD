#===============================================================================
# ** Game_Player
#-------------------------------------------------------------------------------
#  This class handles the player. Its functions include event starting
#  determinants and map scrolling. Refer to "$game_player" for the one
#  instance of this class.
#===============================================================================
class Game_Player < Game_Character
  attr_accessor :charsetData
  attr_accessor :encounter_count

  SCREEN_CENTER_X = ((Settings::SCREEN_WIDTH / 2) - (Game_Map::TILE_WIDTH / 2)) * Game_Map::X_SUBPIXELS
  SCREEN_CENTER_Y = ((Settings::SCREEN_HEIGHT / 2) - (Game_Map::TILE_HEIGHT / 2)) * Game_Map::Y_SUBPIXELS
  # Time in seconds for one cycle of bobbing (playing 4 charset frames) while
  # surfing or diving.
  SURF_BOB_DURATION = 1.5
  # Time in seconds for a bump into an object to take place. 0.5 is double the
  # time taken to walk 1 step.
  BUMP_DURATION = 0.5
  # The order of directions when spinning on the spot (down, left, up, right).
  SPIN_CLOCKWISE        = [2, 4, 8, 6]
  SPIN_COUNTERCLOCKWISE = [2, 6, 8, 4]

  def initialize(*arg)
    super(*arg)
    @lastdir = 0
    @lastdirframe = 0
  end

  def map
    @map = nil
    return $game_map
  end

  def map_id
    return $game_map.map_id
  end

  def screen_z(height = 0)
    return 998 if soar_lift > 0   # In the air (soaring)
    ret = super
    return ret + 1
  end

  def pattern
    return @bump_pattern || super
  end

  def has_follower?
    return $PokemonGlobal.followers.length > 0
  end

  def can_map_transfer_with_follower?
    return $PokemonGlobal.followers.length == 0
  end

  def can_ride_vehicle_with_follower?
    return $PokemonGlobal.followers.length == 0
  end

  #-----------------------------------------------------------------------------

  def can_run?
    return @move_speed > 3 if @move_route_forcing
    return false if $game_temp.in_menu || $game_temp.in_battle ||
                    $game_temp.message_window_showing || pbMapInterpreterRunning?
    return false if !$player.has_running_shoes && !$PokemonGlobal.diving &&
                    !$PokemonGlobal.surfing && !$PokemonGlobal.bicycle
    return false if jumping?
    return false if pbTerrainTag.must_walk
    return ($PokemonSystem.runstyle == 1) ^ Input.press?(Input::BACK)
  end

  def set_movement_type(type)
    ride_kind = pbRideMovementKind(type)
    type = :walking if ride_kind == :soar   # Soaring moves like walking until the ride speed is applied
    meta = GameData::PlayerMetadata.get($player&.character_ID || 1)
    new_charset = nil
    case type
    when :fishing
      new_charset = pbGetPlayerCharset(meta.fish_charset)
    when :surf_fishing
      new_charset = pbGetPlayerCharset(meta.surf_fish_charset)
    when :diving, :diving_fast, :diving_jumping, :diving_stopped
      self.move_speed = 3 if !@move_route_forcing
      new_charset = pbGetPlayerCharset(meta.dive_charset)
    when :surfing, :surfing_fast, :surfing_jumping, :surfing_stopped, :riding_water_current
      if !@move_route_forcing
        self.move_speed = (type == :surfing_jumping) ? 3 : 4
      end
      new_charset = pbGetPlayerCharset(meta.surf_charset)
    when :descending_waterfall, :ascending_waterfall
      self.move_speed = 2 if !@move_route_forcing
      new_charset = pbGetPlayerCharset(meta.surf_charset)
    when :cycling, :cycling_fast, :cycling_jumping, :cycling_stopped
      if !@move_route_forcing
        self.move_speed = (type == :cycling_jumping) ? 3 : 5
      end
      new_charset = pbGetPlayerCharset(meta.cycle_charset)
    when :running
      self.move_speed = 4 if !@move_route_forcing
      new_charset = pbGetPlayerCharset(meta.run_charset)
    when :ice_sliding
      self.move_speed = 4 if !@move_route_forcing
      new_charset = pbGetPlayerCharset(meta.walk_charset)
    else   # :walking, :jumping, :walking_stopped
      self.move_speed = 3 if !@move_route_forcing
      new_charset = pbGetPlayerCharset(meta.walk_charset)
    end
    @character_name = new_charset if new_charset
    set_ride_movement(ride_kind)
    slow_down_in_deep_terrain
  end

  # Ridden Pokémon: the player's charset and speed while riding or soaring, and
  # the speed of the Pokémon that used Surf or Dive.
  def set_ride_movement(kind)
    return if kind.nil?
    if kind == :ride || kind == :soar
      new_charset = pbGetPlayerCharset(pbRideCharset(kind, pbRideRecord))
      @character_name = new_charset if new_charset
    end
    return if @move_route_forcing
    mult = pbRideSpeedMultiplier(kind)
    return if mult.nil?
    @move_time = Settings::RIDE_BASE_MOVE_TIME / mult
    # Keeps the stock thresholds: >= 5 is the (slower animating) bike speed.
    @move_speed = (mult >= 2.5) ? 5 : ((mult >= 1.75) ? 4 : 3)
  end

  # Deep terrain slows down the step that is about to begin.
  def slow_down_in_deep_terrain
    return if @move_route_forcing || !@move_time
    return if !deep_terrain_applies? || $PokemonGlobal.ice_sliding
    return if $PokemonGlobal.descending_waterfall || $PokemonGlobal.ascending_waterfall
    # Ride Pokémon with the :deep_terrain ability (e.g. Mudsdale) aren't slowed
    return if pbRideAbility?(:deep_terrain)
    factor = pbTerrainSpeedFactor(self.map, @x, @y)
    @move_time /= factor if factor < 1.0
  end

  # Called when the player's character or outfit changes. Assumes the player
  # isn't moving.
  def refresh_charset
    meta = GameData::PlayerMetadata.get($player&.character_ID || 1)
    new_charset = nil
    if $PokemonGlobal&.diving
      new_charset = pbGetPlayerCharset(meta.dive_charset)
    elsif $PokemonGlobal&.surfing
      new_charset = pbGetPlayerCharset(meta.surf_charset)
    elsif $PokemonGlobal&.bicycle
      new_charset = pbGetPlayerCharset(meta.cycle_charset)
    else
      new_charset = pbGetPlayerCharset(meta.walk_charset)
    end
    @character_name = new_charset if new_charset
    set_movement_type(:walking_stopped) if pbRiding?
  end

  #-----------------------------------------------------------------------------

  def bump_into_object
    # Riding into water starts surfing, and running into a tree/rock/sludge
    # pile/whirlpool/waterfall with the right ridden Pokémon deals with it.
    return if pbRequestAutoSurf
    return if pbRequestAbilityEvent
    return if @move_route_forcing
    return if @bump_time_start && (System.uptime - @bump_time_start < BUMP_DURATION)
    pbSEPlay("Player bump")
    $stats.bump_count += 1
    @bump_time_start = System.uptime
  end

  def end_bump_into_object
    @bump_time_start = nil
    @bump_pattern = nil
  end

  def bumping_into_object?
    return !@bump_time_start.nil?
  end

  def add_move_distance_to_stats(distance = 1)
    if $PokemonGlobal&.diving || $PokemonGlobal&.surfing
      $stats.distance_surfed += distance
    elsif $PokemonGlobal&.bicycle
      $stats.distance_cycled += distance
    else
      $stats.distance_walked += distance
    end
    $stats.distance_slid_on_ice += distance if $PokemonGlobal.ice_sliding
  end

  def move_generic(dir, turn_enabled = true)
    turn_generic(dir, true) if turn_enabled
    if !$game_temp.encounter_triggered
      if can_move_in_direction?(dir)
        end_bump_into_object
        x_offset = (dir == 4) ? -1 : (dir == 6) ? 1 : 0
        y_offset = (dir == 8) ? -1 : (dir == 2) ? 1 : 0
        # Jump over ledges
        if pbFacingTerrainTag.ledge
          if jumpForward(2)
            pbSEPlay("Player jump")
            increase_steps
          end
          return
        elsif pbFacingTerrainTag.waterfall_crest && dir == 2
          $PokemonGlobal.descending_waterfall = true
          $game_player.through = true
          $stats.waterfalls_descended += 1
        end
        # Jumping out of surfing back onto land
        return if pbEndSurf(x_offset, y_offset)
        # General movement
        turn_generic(dir, true)
        if !$game_temp.encounter_triggered
          @move_initial_x = @x
          @move_initial_y = @y
          @x += x_offset
          @y += y_offset
          @move_timer = 0.0
          add_move_distance_to_stats(x_offset.abs + y_offset.abs)
          increase_steps
        end
      elsif !check_event_trigger_touch(dir)
        bump_into_object
      end
    end
    $game_temp.encounter_triggered = false
  end

  def turn_generic(dir, keep_enc_indicator = false)
    old_direction = @direction
    super(dir)
    if @direction != old_direction && !@move_route_forcing && !pbMapInterpreterRunning?
      end_bump_into_object
      EventHandlers.trigger(:on_player_change_direction)
      $game_temp.encounter_triggered = false if !keep_enc_indicator
    end
  end

  def jump(x_plus, y_plus)
    old_x = @x
    old_y = @y
    super
    add_move_distance_to_stats(x_plus.abs + y_plus.abs) if @x != old_x || @y != old_y
  end

  #-----------------------------------------------------------------------------

  def pbTerrainTag(countBridge = false)
    return GameData::TerrainTag.get(:None) if pbSoaring?
    return $map_factory.getTerrainTagFromCoords(self.map.map_id, @x, @y, countBridge) if $map_factory
    return $game_map.terrain_tag(@x, @y, countBridge)
  end

  def pbFacingEvent(ignoreInterpreter = false)
    return nil if $game_system.map_interpreter.running? && !ignoreInterpreter
    # Check the tile in front of the player for events
    new_x = @x + ((@direction == 6) ? 1 : (@direction == 4) ? -1 : 0)
    new_y = @y + ((@direction == 2) ? 1 : (@direction == 8) ? -1 : 0)
    return nil if !$game_map.valid?(new_x, new_y)
    $game_map.events.each_value do |event|
      next if !event.at_coordinate?(new_x, new_y)
      next if event.jumping? || event.over_trigger?
      return event
    end
    # If the tile in front is a counter, check one tile beyond that for events
    if $game_map.counter?(new_x, new_y)
      new_x += ((@direction == 6) ? 1 : (@direction == 4) ? -1 : 0)
      new_y += ((@direction == 2) ? 1 : (@direction == 8) ? -1 : 0)
      $game_map.events.each_value do |event|
        next if !event.at_coordinate?(new_x, new_y)
        next if event.jumping? || event.over_trigger?
        return event
      end
    end
    return nil
  end

  def pbFacingTerrainTag(dir = nil)
    return GameData::TerrainTag.get(:None) if pbSoaring?
    dir = self.direction if !dir
    return $map_factory.getFacingTerrainTag(dir, self) if $map_factory
    facing = pbFacingTile(dir, self)
    return $game_map.terrain_tag(facing[1], facing[2])
  end

  # Passable Determinants
  #     x : x-coordinate
  #     y : y-coordinate
  #     d : direction (0, 2, 4, 6, 8)
  #         * 0 = Determines if all directions are impassable (for jumping)
  def passable?(x, y, dir, strict = false)
    # Get new coordinates
    new_x = x + ((dir == 6) ? 1 : (dir == 4) ? -1 : 0)
    new_y = y + ((dir == 2) ? 1 : (dir == 8) ? -1 : 0)
    # If coordinates are outside of map
    return false if !$game_map.validLax?(new_x, new_y)
    if pbSoaring?
      # Flying over (almost) everything. At the edge of the map the rules below
      # handle connected maps.
      return !pbNoSoarTile?($game_map, new_x, new_y) if $game_map.valid?(new_x, new_y)
    else
      # Climbable rock (Rock Climb)
      climb = pbClimbPassable(self, x, y, new_x, new_y, dir)
      return climb if !climb.nil?
      # Tall grass etc. can't be entered while riding, like with the bike
      if pbRideMovesPlayer? && Settings::RIDE_BLOCKED_BY_MUST_WALK && $game_map.valid?(new_x, new_y)
        tag = $game_map.terrain_tag(new_x, new_y)
        return false if tag.must_walk || tag.must_walk_or_run
      end
    end
    if !$game_map.valid?(new_x, new_y)
      return false if !$map_factory
      return $map_factory.isPassableFromEdge?(new_x, new_y, 10 - dir)
    end
    # If debug mode is ON and Ctrl key was pressed
    return true if $DEBUG && Input.press?(Input::CTRL)
    return super
  end

  # Set Map Display Position to Center of Screen
  def center(x, y)
    self.map.display_x = (x * Game_Map::REAL_RES_X) - SCREEN_CENTER_X
    self.map.display_y = (y * Game_Map::REAL_RES_Y) - SCREEN_CENTER_Y
  end

  # Move to Designated Position
  #     x : x-coordinate
  #     y : y-coordinate
  def moveto(x, y)
    super
    center(x, y)
    make_encounter_count
  end

  # Make Encounter Count
  def make_encounter_count
    # Image of two dice rolling
    if $game_map.map_id != 0
      n = $game_map.encounter_step
      @encounter_count = rand(n) + rand(n) + 1
    end
  end

  def refresh
    @opacity    = 255
    @blend_type = 0
  end

  #-----------------------------------------------------------------------------

  def pbTriggeredTrainerEvents(triggers, checkIfRunning = true, trainer_only = false)
    return [] if pbSoaring?
    result = []
    # If event is running
    return result if checkIfRunning && $game_system.map_interpreter.running?
    # All event loops
    $game_map.events.each_value do |event|
      next if !triggers.include?(event.trigger)
      next if !event.name[/trainer\((\d+)\)/i] && (trainer_only || !event.name[/sight\((\d+)\)/i])
      distance = $~[1].to_i
      next if !pbEventCanReachPlayer?(event, self, distance)
      next if event.jumping? || event.over_trigger?
      result.push(event)
    end
    return result
  end

  def pbTriggeredCounterEvents(triggers, checkIfRunning = true)
    return [] if pbSoaring?
    result = []
    # If event is running
    return result if checkIfRunning && $game_system.map_interpreter.running?
    # All event loops
    $game_map.events.each_value do |event|
      next if !triggers.include?(event.trigger)
      next if !event.name[/counter\((\d+)\)/i]
      distance = $~[1].to_i
      next if !pbEventFacesPlayer?(event, self, distance)
      next if event.jumping? || event.over_trigger?
      result.push(event)
    end
    return result
  end

  def check_event_trigger_after_turning; end

  def pbCheckEventTriggerFromDistance(triggers)
    return false if pbSoaring?
    events = pbTriggeredTrainerEvents(triggers)
    events.concat(pbTriggeredCounterEvents(triggers))
    return false if events.length == 0
    ret = false
    events.each do |event|
      event.start
      ret = true if event.starting
    end
    return ret
  end

  # Trigger event(s) at the same coordinates as self with the appropriate
  # trigger(s) that can be triggered
  def check_event_trigger_here(triggers)
    return false if pbSoaring?
    result = false
    # If event is running
    return result if $game_system.map_interpreter.running?
    # All event loops
    $game_map.events.each_value do |event|
      # If event coordinates and triggers are consistent
      next if !event.at_coordinate?(@x, @y)
      next if !triggers.include?(event.trigger)
      # If starting determinant is same position event (other than jumping)
      next if event.jumping? || !event.over_trigger?
      event.start
      result = true if event.starting
    end
    return result
  end

  # Front Event Starting Determinant
  def check_event_trigger_there(triggers)
    return false if pbSoaring?
    result = false
    # If event is running
    return result if $game_system.map_interpreter.running?
    # Calculate front event coordinates
    new_x = @x + ((@direction == 6) ? 1 : (@direction == 4) ? -1 : 0)
    new_y = @y + ((@direction == 2) ? 1 : (@direction == 8) ? -1 : 0)
    return false if !$game_map.valid?(new_x, new_y)
    # All event loops
    $game_map.events.each_value do |event|
      next if !triggers.include?(event.trigger)
      # If event coordinates and triggers are consistent
      next if !event.at_coordinate?(new_x, new_y)
      # If starting determinant is front event (other than jumping)
      next if event.jumping? || event.over_trigger?
      event.start
      result = true if event.starting
    end
    # If fitting event is not found
    if result == false && $game_map.counter?(new_x, new_y)
      # Calculate coordinates of 1 tile further away
      new_x += ((@direction == 6) ? 1 : (@direction == 4) ? -1 : 0)
      new_y += ((@direction == 2) ? 1 : (@direction == 8) ? -1 : 0)
      return false if !$game_map.valid?(new_x, new_y)
      # All event loops
      $game_map.events.each_value do |event|
        next if !triggers.include?(event.trigger)
        # If event coordinates and triggers are consistent
        next if !event.at_coordinate?(new_x, new_y)
        # If starting determinant is front event (other than jumping)
        next if event.jumping? || event.over_trigger?
        event.start
        result = true if event.starting
      end
    end
    return result
  end

  # Touch Event Starting Determinant
  def check_event_trigger_touch(dir)
    return false if pbSoaring?
    result = false
    return result if $game_system.map_interpreter.running?
    # All event loops
    x_offset = (dir == 4) ? -1 : (dir == 6) ? 1 : 0
    y_offset = (dir == 8) ? -1 : (dir == 2) ? 1 : 0
    $game_map.events.each_value do |event|
      next if ![1, 2].include?(event.trigger)   # Player touch, event touch
      # If event coordinates and triggers are consistent
      next if !event.at_coordinate?(@x + x_offset, @y + y_offset)
      if event.name[/(?:sight|trainer)\((\d+)\)/i]
        distance = $~[1].to_i
        next if !pbEventCanReachPlayer?(event, self, distance)
      elsif event.name[/counter\((\d+)\)/i]
        distance = $~[1].to_i
        next if !pbEventFacesPlayer?(event, self, distance)
      end
      # If starting determinant is front event (other than jumping)
      next if event.jumping? || event.over_trigger?
      event.start
      result = true if event.starting
    end
    return result
  end

  #-----------------------------------------------------------------------------

  def update
    clear_finished_hop
    last_real_x = @real_x
    last_real_y = @real_y
    @last_terrain_tag = pbTerrainTag
    super
    update_stop if $game_temp.in_menu && @stopped_last_frame
    update_screen_position(last_real_x, last_real_y)
    # Update dependent events
    if (!@moved_last_frame || @stopped_last_frame) && (moving? || jumping?)
      $game_temp.followers.move_followers
    end
    $game_temp.followers.update
    update_event_triggering
    update_spin
    update_idle_state
    step_soar_lift
    update_hover_idle
    return if soar_busy? || !$PokemonGlobal || !pbRiding?
    check_ride_valid
  end

  def update_command_new
    dir = Input.dir4(@moved_last_frame)
    if $PokemonGlobal.forced_movement?
      move_forward
      @last_input_time = nil
      return
    elsif dir <= 0
      @last_input_time = nil
      return
    end
    return if pbMapInterpreterRunning? || $game_temp.message_window_showing ||
              $game_temp.in_mini_update || $game_temp.in_menu
    # Move player in the direction the directional button is being pressed
    if @moved_last_frame ||
       (dir == direction && (!@last_input_time || System.uptime - @last_input_time >= 0.075))
      case dir
      when 2 then move_down
      when 4 then move_left
      when 6 then move_right
      when 8 then move_up
      end
      @last_input_time = nil
    elsif dir != direction
      case dir
      when 2 then turn_down
      when 4 then turn_left
      when 6 then turn_right
      when 8 then turn_up
      end
      @last_input_time = System.uptime
    end
  end

  def update_move
    update_movement_type_on_moving_after_stopped if !@moved_last_frame || @stopped_last_frame   # Started a new step
    was_jumping = jumping?
    super
    if was_jumping && !jumping? && !@transparent && (@tile_id > 0 || @character_name != "")
      if !$PokemonGlobal.surfing || $game_temp.ending_surf
        spriteset = $scene.spriteset(map_id)
        spriteset&.addUserAnimation(Settings::DUST_ANIMATION_ID, self.x, self.y, true, 1)
      end
    end
  end

  def update_movement_type_on_moving_after_stopped
    if $PokemonGlobal.ice_sliding || @last_terrain_tag.ice
      set_movement_type(:ice_sliding)
    elsif $PokemonGlobal.descending_waterfall
      set_movement_type(:descending_waterfall)
    elsif $PokemonGlobal.ascending_waterfall
      set_movement_type(:ascending_waterfall)
    elsif $PokemonGlobal.riding_water_current
      set_movement_type(:riding_water_current)
    else
      faster = can_run?
      if $PokemonGlobal&.diving
        set_movement_type((faster) ? :diving_fast : :diving)
      elsif $PokemonGlobal&.surfing
        set_movement_type((faster) ? :surfing_fast : :surfing)
      elsif $PokemonGlobal&.bicycle
        set_movement_type((faster) ? :cycling_fast : :cycling)
      else
        set_movement_type((faster) ? :running : :walking)
      end
    end
    if jumping?
      if $PokemonGlobal&.diving
        set_movement_type(:diving_jumping)
      elsif $PokemonGlobal&.surfing
        set_movement_type(:surfing_jumping)
      elsif $PokemonGlobal&.bicycle
        set_movement_type(:cycling_jumping)
      else
        set_movement_type(:jumping)   # Walking speed/charset while jumping
      end
    end
  end

  def update_stop
    update_movement_type_on_being_stopped if @stopped_last_frame
    super
  end

  def update_movement_type_on_being_stopped
    if $PokemonGlobal&.diving
      set_movement_type(:diving_stopped)
    elsif $PokemonGlobal&.surfing
      set_movement_type(:surfing_stopped)
    elsif $PokemonGlobal&.bicycle
      set_movement_type(:cycling_stopped)
    else
      set_movement_type(:walking_stopped)
    end
  end

  def update_pattern
    # Bobbing up and down on/in water
    if $PokemonGlobal&.surfing || $PokemonGlobal&.diving
      bob_pattern = (4 * System.uptime / SURF_BOB_DURATION).to_i % 4
      @pattern = bob_pattern if !@lock_pattern
      @pattern_surf = bob_pattern
      @bob_height = (bob_pattern >= 2) ? 2 : 0
      @anime_count = 0
    else
      @bob_height = 0
      super
    end
    # Bumping into an object
    if bumping_into_object? && !$PokemonGlobal&.surfing && !$PokemonGlobal&.diving
      pattern_time = BUMP_DURATION / 2   # 2 frames per step animation
      bump_time = System.uptime - @bump_time_start
      if bump_time >= BUMP_DURATION
        end_bump_into_object
      else
        bump_frame = (bump_time / pattern_time).floor
        @bump_pattern = (bump_frame + 1) % 4
      end
    end
    # Charsets with more than 4 frames: stretch the bobbing and bumping above
    # across all of the charset's frames
    frames = frame_count
    return if frames == Settings::CHARSET_LEGACY_FRAMES
    if $PokemonGlobal&.surfing || $PokemonGlobal&.diving
      if !@lock_pattern
        phase = (System.uptime / SURF_BOB_DURATION) % 1.0
        @pattern = (phase * frames).floor
      end
      # @pattern_surf and @bob_height stay on the 4-step cycle above, because
      # the surf/dive base sprite sheets are still 4 frames.
    elsif bumping_into_object?
      # Stock shows 2 frames across BUMP_DURATION; scale that with frames.
      pattern_time = BUMP_DURATION / (frames / 2.0)
      bump_frame = ((System.uptime - @bump_time_start) / pattern_time).floor
      @bump_pattern = (bump_frame + 1) % frames
    end
  end

  # Track the player on-screen as they move.
  def update_screen_position(last_real_x, last_real_y)
    return if self.map.scrolling? || !(@moved_last_frame || @moved_this_frame)
    if (@real_x < last_real_x && @real_x < $game_map.display_x + SCREEN_CENTER_X) ||
       (@real_x > last_real_x && @real_x > $game_map.display_x + SCREEN_CENTER_X)
      self.map.display_x += @real_x - last_real_x
    end
    if (@real_y < last_real_y && @real_y < $game_map.display_y + SCREEN_CENTER_Y) ||
       (@real_y > last_real_y && @real_y > $game_map.display_y + SCREEN_CENTER_Y)
      self.map.display_y += @real_y - last_real_y
    end
  end

  def update_event_triggering
    return if pbSoaring?
    return if moving? || jumping? || $PokemonGlobal.forced_movement?
    # Try triggering events upon walking into them/in front of them
    if @moved_this_frame
      $game_temp.followers.turn_followers
      result = pbCheckEventTriggerFromDistance([2])
      # Event determinant is via touch of same position event
      result |= check_event_trigger_here([1, 2])
      # No events triggered, try other event triggers upon finishing a step
      pbOnStepTaken(result)
    end
  end

  #-----------------------------------------------------------------------------
  # Soaring (Ride Pokémon): the player's height above the ground
  #-----------------------------------------------------------------------------
  # Height above the ground in pixels (0 = on the ground).
  def soar_lift
    @soar_lift = (pbSoaring? ? Settings::SOAR_HEIGHT.to_f : 0.0) if @soar_lift.nil?
    return @soar_lift
  end

  def soar_lift=(value)
    @soar_lift = value.to_f
    @soar_lift_time = nil
  end

  def soar_lift_target=(value)
    @soar_lift_target = value.to_f
  end

  # Moves the lift towards its target. Called every update, and by the
  # take-off/landing loop.
  def step_soar_lift
    now = System.uptime
    last = @soar_lift_time
    @soar_lift_time = now
    target = @soar_lift_target
    return if target.nil?
    lift = soar_lift
    return if lift == target
    if last.nil? || now < last
      elapsed = 0.0
    else
      elapsed = [now - last, 0.25].min
    end
    step = Settings::SOAR_HEIGHT * elapsed / Settings::SOAR_RISE_TIME
    if lift < target
      @soar_lift = [lift + step, target].min
    else
      @soar_lift = [lift - step, target].max
    end
  end

  def soar_busy?
    return @soar_busy == true
  end

  def soar_busy=(value)
    @soar_busy = value
  end

  def name
    return pbSoaring? ? "Player airborne" : "Player"
  end

  # Other characters treat the player as not being in the way while flying.
  def through
    return true if pbSoaring?
    return super
  end

  def bush_depth
    return 0 if pbSoaring?
    return super
  end

  def screen_y
    return super - soar_lift.round
  end

  #-----------------------------------------------------------------------------
  # Deep terrain: sinking
  #-----------------------------------------------------------------------------
  def calculate_bush_depth
    super
    return if !deep_terrain_applies?
    sink = pbTerrainSinkDepth(self.map, @x, @y)
    if moving?
      # Easing in or out: only as deep as the shallower of the two tiles
      bx = @x + (@direction == 4 ? 1 : @direction == 6 ? -1 : 0)
      by = @y + (@direction == 8 ? 1 : @direction == 2 ? -1 : 0)
      sink = [sink, pbTerrainSinkDepth(self.map, bx, by)].min
    end
    @bush_depth = [@bush_depth || 0, sink].max
  end

  def deep_terrain_applies?
    return false if @tile_id.to_i > 0 || @always_on_top || jumping?
    return false if $PokemonGlobal.nil? || $PokemonGlobal.surfing || $PokemonGlobal.diving
    return false if pbSoaring?
    return true
  end

  #-----------------------------------------------------------------------------
  # Poses (read by Sprite_Character): ledge hops, ice slides and spinning
  #-----------------------------------------------------------------------------
  def jumpForward(distance = 1)
    ledge = Settings::HOP_ENABLED && pbFacingTerrainTag.ledge
    ret = super
    @ledge_hop = true if ledge && jumping?
    return ret
  end

  # :hop, :slide, :spin or nil
  def terrain_pose
    return :hop if @ledge_hop && jumping?
    if Settings::SLIDE_ENABLED && $PokemonGlobal&.ice_sliding && !jumping?
      @slide_start ||= System.uptime
      return :slide
    end
    @slide_start = nil
    return :spin if spin_pose_active?
    return nil
  end

  def slide_start_time
    return @slide_start || System.uptime
  end

  # Which frame (0 until frame_count) of the sheet for a pose to show.
  def pose_frame(pose, frame_count)
    case pose
    when :hop
      return (hop_fraction * frame_count).floor
    when :spin
      return spin_frame % frame_count
    else   # :slide
      elapsed = System.uptime - slide_start_time
      return (elapsed / Settings::SLIDE_FRAME_TIME).floor % frame_count
    end
  end

  # How far through the current jump (0-1).
  def hop_fraction
    return [[@jump_fraction.to_f, 0.0].max, 0.999].min
  end

  def clear_finished_hop
    @ledge_hop = false if @ledge_hop && !jumping?
  end

  #-----------------------------------------------------------------------------
  # Spinning in place
  #-----------------------------------------------------------------------------
  def spinning?
    return !@spin_dir.nil?
  end

  # Why the player can't spin right now (a symbol), or nil if they can.
  def spin_blocked_reason
    return :disabled if !Settings::SPIN_ENABLED
    return :moving if moving? || jumping?
    return :move_route if @move_route_forcing || @lock_pattern
    return :hidden if @transparent
    return :bumping if bumping_into_object?
    return :direction_fixed if @direction_fix
    return :menu if $game_temp&.in_menu || $game_temp&.in_mini_update
    return :message if $game_temp&.message_window_showing
    return :event if pbMapInterpreterRunning?
    return :forced_movement if $PokemonGlobal&.forced_movement?
    return :fishing if $PokemonGlobal&.fishing
    return :direction_key if Input.dir4 != 0
    return :bicycle if $PokemonGlobal&.bicycle
    return :soaring if pbSoaring?
    return :not_on_map if !$scene.is_a?(Scene_Map)
    return nil
  end

  def can_spin?
    return spin_blocked_reason.nil?
  end

  # True while the spin pose should show (a little after each quarter turn,
  # so it holds between turns and ends just after the button is released).
  def spin_pose_active?
    # (saved with the player, but uptime restarts with the game: drop an old one)
    @spin_pose_until = nil if @spin_pose_until && @spin_pose_until > System.uptime + 5.0
    return !@spin_pose_until.nil? && System.uptime < @spin_pose_until
  end

  # Which frame of the spin sheet to show. Advances by one every quarter turn.
  def spin_frame
    return @spin_frame || 0
  end

  def update_spin
    cw  = Input.press?(Input::SPIN_CW)
    ccw = Input.press?(Input::SPIN_CCW)
    want = (cw == ccw) ? nil : (cw ? :cw : :ccw)
    if !want
      finish_spin_session
      return
    end
    if spin_blocked_reason
      cancel_spin_session
      return
    end
    now = System.uptime
    if @spin_dir != want
      # Pressed just now (or switched direction): holding Run at that moment
      # picks the fast speed
      finish_spin_session
      @spin_dir = want
      @spin_fast = Input.press?(Input::BACK)
      @spin_next = now
      @spin_session_start = now
    end
    return if now < @spin_next
    step = @spin_fast ? Settings::SPIN_FAST_STEP_TIME : Settings::SPIN_STEP_TIME
    spin_one_quarter(want, step)
    @spin_next = now + step
  end

  # A spin is one continuous hold of a spin button. When it ends normally
  # (button released, or switched to the other direction), listeners get
  # :on_player_spin_end with the direction (:cw or :ccw), how many seconds it
  # lasted and whether it was a fast spin.
  def finish_spin_session
    dir = @spin_dir
    start = @spin_session_start
    fast = @spin_fast
    @spin_dir = nil
    @spin_session_start = nil
    return if !dir || !start
    EventHandlers.trigger(:on_player_spin_end, dir, System.uptime - start, fast)
  end

  # Interrupted (menu opened, started walking...): nothing is reported
  def cancel_spin_session
    @spin_dir = nil
    @spin_session_start = nil
  end

  def spin_one_quarter(which, step = Settings::SPIN_STEP_TIME)
    order = (which == :cw) ? SPIN_CLOCKWISE : SPIN_COUNTERCLOCKWISE
    @direction = order[(order.index(@direction).to_i + 1) % 4]
    @pattern = @original_pattern if @original_pattern
    @stop_count = 0
    @spin_frame = (@spin_frame || 0) + 1
    @spin_pose_until = System.uptime + step + 0.05
    # Turning cancels the idle animation straight away
    reset_idle
  end

  #-----------------------------------------------------------------------------
  # Standing and idle animations
  #-----------------------------------------------------------------------------
  # Bumping into an object and bobbing on water are animations of the walking
  # sheet, not standing poses.
  def standing_still?
    return false if bumping_into_object? || $PokemonGlobal&.surfing || $PokemonGlobal&.diving
    return super
  end

  # True while the idle animation is requested: after standing still for a
  # while, or (soaring, surfing, diving) a few moments after stopping.
  def idle_requested?
    return true if hover_idle_active?
    return !@idle_anim_start.nil?
  end

  # System.uptime at which the idle animation began (its first frame).
  def idle_start_time
    return @hover_idle_start if hover_idle_active?
    return @idle_anim_start
  end

  def reset_idle
    @idle_still_since = nil
    @idle_anim_start  = nil
  end

  def update_idle_state
    if !Settings::CHARSET_IDLE_ENABLED
      reset_idle
      return
    end
    now = System.uptime
    last = @idle_last_tick
    @idle_last_tick = now
    # First update, a freshly loaded save (System.uptime restarts from 0), or
    # a long gap because the player was in a menu/battle/other scene.
    if last.nil? || now < last || (now - last) > Settings::CHARSET_IDLE_RESET_GAP
      @idle_last_direction = @direction
      reset_idle
      return
    end
    if idle_blocked?
      reset_idle
      return
    end
    @idle_still_since ||= now
    if @idle_anim_start.nil? && (now - @idle_still_since) >= Settings::CHARSET_IDLE_DELAY
      @idle_anim_start = now
    end
  end

  # Anything that counts as "the player is doing something".
  def idle_blocked?
    turned = (@idle_last_direction != @direction)
    @idle_last_direction = @direction
    return true if turned
    return true if moving? || jumping? || @moved_this_frame
    return true if @transparent || @move_route_forcing || @lock_pattern
    return true if bumping_into_object?
    return true if $game_temp&.in_menu || $game_temp&.message_window_showing ||
                   $game_temp&.in_mini_update
    return true if pbMapInterpreterRunning?
    return true if $PokemonGlobal&.forced_movement? || $PokemonGlobal&.fishing
    return true if Settings::CHARSET_IDLE_RESET_ON_INPUT && idle_input_active?
    return false
  end

  def idle_input_active?
    return true if Input.dir4 != 0
    return [Input::USE, Input::BACK, Input::ACTION].any? { |button| Input.press?(button) }
  end

  # Idle animation while soaring, surfing and diving. Uses the idle sheet
  # ("<current sheet>_idle", e.g. trainer_POKEMONTRAINER_ride_CHARIZARD_idle),
  # but starts a few seconds (or fractions of one) after stopping instead of
  # after CHARSET_IDLE_DELAY.
  def hover_idle_active?
    return !@hover_idle_start.nil? && !hover_idle_delay.nil?
  end

  # Seconds to stand still for the current kind of travel (nil = none).
  def hover_idle_delay
    return Settings::SOAR_IDLE_DELAY if pbSoaring?
    return Settings::DIVE_IDLE_DELAY if $PokemonGlobal&.diving
    return Settings::SURF_IDLE_DELAY if $PokemonGlobal&.surfing
    return nil
  end

  def update_hover_idle
    delay = hover_idle_delay
    mode = pbSoaring? ? :soar : ($PokemonGlobal&.diving ? :dive : ($PokemonGlobal&.surfing ? :surf : nil))
    now = System.uptime
    last = @hover_idle_tick
    @hover_idle_tick = now
    turned = (@hover_idle_direction != @direction)
    @hover_idle_direction = @direction
    changed = (@hover_idle_mode != mode)
    @hover_idle_mode = mode
    active = delay && !changed && !soar_busy? &&
             (mode != :soar || soar_lift >= Settings::SOAR_HEIGHT) &&
             !moving? && !jumping? && !@move_route_forcing && !@transparent &&
             !bumping_into_object? && Input.dir4 == 0 && !turned &&
             !(last.nil? || now < last || (now - last) > Settings::CHARSET_IDLE_RESET_GAP) &&
             !$game_temp.in_menu && !$game_temp.message_window_showing && !pbMapInterpreterRunning? &&
             !$PokemonGlobal&.fishing && !$PokemonGlobal&.forced_movement?
    if !active
      @hover_idle_still_since = nil
      @hover_idle_start = nil
      return
    end
    @hover_idle_still_since ||= now
    @hover_idle_start = now if @hover_idle_start.nil? && (now - @hover_idle_still_since) >= delay
  end

  # The ridden Pokémon is no longer able to carry the player (fainted, left
  # the party): get off, unless in the air.
  def check_ride_valid
    return if pbSoaring? || moving? || jumping? || @move_route_forcing
    pkmn = pbRideLivePokemon(pbRideRecord)
    return if pkmn && !pkmn.egg? && !pkmn.fainted?
    pbRideDismount(false)
  end
end

#===============================================================================
#
#===============================================================================
def pbGetPlayerCharset(charset, trainer = nil, force = false)
  trainer = $player if !trainer
  outfit = (trainer) ? trainer.outfit : 0
  return nil if !force && $game_player&.charsetData &&
                $game_player.charsetData[0] == trainer.character_ID &&
                $game_player.charsetData[1] == charset &&
                $game_player.charsetData[2] == outfit
  $game_player.charsetData = [trainer.character_ID, charset, outfit] if $game_player
  ret = charset
  if pbResolveBitmap("Graphics/Characters/" + ret + "_" + outfit.to_s)
    ret = ret + "_" + outfit.to_s
  end
  return ret
end

def pbUpdateVehicle
  if $PokemonGlobal&.diving
    $game_player.set_movement_type(:diving_stopped)
  elsif $PokemonGlobal&.surfing
    $game_player.set_movement_type(:surfing_stopped)
  elsif $PokemonGlobal&.bicycle
    $game_player.set_movement_type(:cycling_stopped)
  else
    $game_player.set_movement_type(:walking_stopped)
  end
end

def pbCancelVehicles(destination = nil, cancel_swimming = true)
  g = $PokemonGlobal
  if g
    # Ridden Pokémon: get off when the next map doesn't allow riding/soaring
    g.ride_mount = nil if g.ride_mount && (!destination || !pbMapAllowsRide?(destination))
    if g.soaring && (!g.ride_mount || !destination || !pbMapAllowsSoar?(destination))
      pbResetFlight
    end
    # Forget which Pokémon used Surf/Dive (unless it is just about to start surfing)
    if cancel_swimming && !$game_temp.ride_keep_mounts
      g.surf_mount = nil
      g.dive_mount = nil
    end
  end
  $PokemonGlobal.surfing = false if cancel_swimming
  $PokemonGlobal.diving  = false if cancel_swimming
  $PokemonGlobal.bicycle = false if !destination || !pbCanUseBike?(destination)
  pbUpdateVehicle
end

def pbCanUseBike?(map_id)
  map_metadata = GameData::MapMetadata.try_get(map_id)
  return false if !map_metadata
  return map_metadata.always_bicycle || map_metadata.can_bicycle || map_metadata.outdoor_map
end

def pbMountBike
  return if pbSoaring?
  $PokemonGlobal.ride_mount = nil if pbRiding?   # Get off a ridden Pokémon first
  return if $PokemonGlobal.bicycle
  $PokemonGlobal.bicycle = true
  $stats.cycle_count += 1
  pbUpdateVehicle
  bike_bgm = GameData::Metadata.get.bicycle_BGM
  pbCueBGM(bike_bgm, 0.4) if bike_bgm
  pbSEPlay("Bicycle")
  pbPokeRadarCancel
end

def pbDismountBike
  return if !$PokemonGlobal.bicycle
  $PokemonGlobal.bicycle = false
  pbUpdateVehicle
  $game_map.autoplayAsCue
end

#===============================================================================
# Deep terrain (Settings::DEEP_TERRAIN): how far a character sinks, and how much
# it slows the player down
#===============================================================================
def pbTerrainSinkDepth(map, x, y)
  return 0 if !map || !map.valid?(x, y)
  info = Settings::DEEP_TERRAIN[map.terrain_tag(x, y).id]
  return 0 if !info || !info[:deep]
  return info[:sink] || (Game_Map::TILE_HEIGHT / 2)
end

# Speed multiplier at a tile (1.0 = no slowdown).
def pbTerrainSpeedFactor(map, x, y)
  return 1.0 if !map || !map.valid?(x, y)
  info = Settings::DEEP_TERRAIN[map.terrain_tag(x, y).id]
  return 1.0 if !info || !info[:deep]
  factor = info[:speed]
  return 1.0 if !factor.is_a?(Numeric) || factor <= 0
  return [factor.to_f, 1.0].min
end

#===============================================================================
# Spinning from events: pbSpinPlayer(turns, clockwise, fast)
# E.g. for a cutscene: pbSpinPlayer(3, true, true)
#===============================================================================
def pbSpinPlayer(turns = 1, clockwise = true, fast = false)
  step = fast ? Settings::SPIN_FAST_STEP_TIME : Settings::SPIN_STEP_TIME
  (turns * 4).to_i.times do
    $game_player.spin_one_quarter(clockwise ? :cw : :ccw, step)
    pbWait(step)
  end
end
