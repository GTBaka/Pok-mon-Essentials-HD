#===============================================================================
# Marin's footprints script
# Modified by GT_Baka for Pokemon Essentials HD
#
# Use :show_tracks and :deep_tracks on the Terrain Tags to add tracks (see Sand)
#===============================================================================
module TerrainTracks

  # Folder of the track graphics.
  FOLDER    = "Graphics/Characters/Tracks/"

  # The amount of time in seconds it takes for tracks to disappear. 
  FADE_OUT_TIME  = 3.2

  # If the event name or graphic name is one of these (lower case, the whole
  # name), it produces bike tracks.
  BIKE_TRACKS = [
    "biker",
    "cyclist",
    "rolycoly"
  ]

  # A configurable X/Y offset (in pixels) for the marks, in case they don't
  # align nicely with the character's graphic.
  WALK_X_OFFSET = 0
  WALK_Y_OFFSET = 0

  # The same, for the player's bike tracks.
  BIKE_X_OFFSET = -8
  BIKE_Y_OFFSET = 0

  # If true, both the player AND the follower leave tracks.
  # If false, only the follower does (while one is visible).
  DUPLICATE_FOOTSTEPS_WITH_FOLLOWER = true

  # If the event name or graphic name is one of these (lower case, the whole
  # name), it doesn't produce tracks.
  NO_TRACKS = [
    "notracks", "no_tracks", "no-tracks", "no.tracks", "!tracks",
    "metapod",
    "kakuna",
    "ekans", "arbok",
    "zubat", "crobat",
    "diglett", "dugtrio",
    "weepinbell", "victreebel",
    "tentacool", "tentacruel",
    "geodude",
    "seel", "dewgong",
    "grimer", "muk",
    "shellder", "cloyster",
    "gastly", "haunter",
    "onix", "steelix",
    "voltorb", "electrode",
    "exeggcute",
    "koffing", "weezing",
    "horsea", "seadra", "kingdra",
    "goldeen", "seaking",
    "jynx",
    "magikarp", "gyarados",
    "lapras",
    "ditto",
    "dratini", "dragonair",
    "chinchou", "lanturn",
    "bellossom",
    "sunkern",
    "misdreavus",
    "unown",
    "pineco", "forretress",
    "dunsparce",
    "qwilfish",
    "slugma", "magcargo",
    "remoraid",
    "mantyke","mantine",
    "pupitar",
    "silcoon", "cascoon",
    "masquerain",
    "gulpin", "swalot",
    "carvanha", "sharpedo",
    "wailmer", "wailord",
    "spoink",
    "seviper",
    "lunatone",
    "solrock",
    "barboach", "whiscash",
    "anorith",
    "feebas", "milotic",
    "castform",
    "shuppet",
    "duskull", "dusknoir",
    "chimecho",
    "glalie", "froslass",
    "spheal", "sealeo", "walrein",
    "clamperl", "huntail", "gorebyss",
    "relicanth",
    "luvdisc",
    "rayquaza",
    "burmy", "wormadam",
    "combee", "vespiquen",
    "drifloon", "drifblim",
    "mismagius",
    "bronzor", "bronzong",
    "carnivine",
    "finneon", "lumineon",
    "magnezone",
    "rotom",
    "giratina_1",
    "cresselia",
    "phione",
    "manaphy",
    "serperior",
    "woobat",
    "tympole",
    "swadloon",
    "whirlipede",
    "cottonee",
    "petilil",
    "basculin",
    "sigilyph",
    "yamask", "cofagrigus",
    "tirtouga",
    "solosis", "duosion", "reuniclus",
    "vanillite", "vanillish", "vanilluxe",
    "escavalier",
    "foongus", "amoonguss",
    "frillish", "jellicent",
    "alomomola",
    "ferroseed",
    "klink", "klang", "klinklang",
    "tynamo", "eelektrik", "eelektross",
    "litwick", "lampent", "chandelure",
    "cryogonal",
    "accelgor",
    "stunfisk",
    "hydreigon",
    "volcarona",
    "tornadus",
    "thundurus",
    "landorus"
  ]

  Track = Struct.new(:map_id, :x, :y, :path, :ox, :oy, :born)

  # The direction names of the graphics: one for each way of walking through a
  # tile, [direction before, direction now] => corner name.
  DIRECTION_NAMES = { 2 => "Down", 4 => "Left", 6 => "Right", 8 => "Up" }
  CORNER_NAMES = {
    [2, 4] => "BottomRight", [2, 6] => "BottomLeft",
    [4, 2] => "TopLeft",     [4, 8] => "BottomLeft",
    [6, 2] => "TopRight",    [6, 8] => "BottomRight",
    [8, 4] => "TopRight",    [8, 6] => "TopLeft"
  }

  @store = Hash.new { |hash, key| hash[key] = [] }
  @last  = {}.compare_by_identity   # character => [map_id, x, y, direction]
  @resolved = {}

  class << self
    def for_map(map_id)
      return @store[map_id]
    end

    def clear
      @store.clear
      @last.clear
    end

    # Called when the current map changes. Marks on maps that are still loaded
    # (maps connected to the new one) are kept, so a trail carries on across the
    # border. Marks on maps that are no longer loaded (warping away) are dropped.
    def map_changed
      factory = $map_factory
      if factory
        @store.delete_if { |map_id, _| !factory.hasMap?(map_id) }
        @last.delete_if { |_, record| !factory.hasMap?(record[0]) }
      else
        clear
      end
      remember($game_player) if $game_player
    end

    def prune(now)
      @store.each_value do |list|
        list.delete_if do |t|
          now < t.born || (now - t.born) > FADE_OUT_TIME
        end
      end
    end

    def opacity_for(track, now)
      remaining = FADE_OUT_TIME - (now - track.born)
      return (255 * [[remaining / FADE_OUT_TIME, 0.0].max, 1.0].min).round
    end

    # Remembers where a character is (without leaving a mark), e.g. on arriving
    # on a map.
    def remember(character)
      @last[character] = [character.map.map_id, character.x, character.y, character.direction]
    end

    # Called when a character has just finished a step.
    def character_stepped(character)
      prev = @last[character]
      remember(character)
      return if !prev
      return if prev[0] != character.map.map_id
      return if (prev[1] - character.x).abs + (prev[2] - character.y).abs != 1   # warps, ledge jumps
      return if character.character_name == "" || character.character_name == "nil" || character.transparent
      player = (character == $game_player)
      return if player && ($PokemonGlobal.surfing || $PokemonGlobal.diving || $PokemonGlobal.ice_sliding)
      return if player && pbSoaring?
      return if excluded?(character)
      return if player && !DUPLICATE_FOOTSTEPS_WITH_FOLLOWER && follower_leaves_tracks?
      # The mark is made on the tile that was just walked off
      map = character.map
      tag = map.terrain_tag(prev[1], prev[2])
      return if !tag.show_tracks
      angle = DIRECTION_NAMES[character.direction]
      corner = CORNER_NAMES[[prev[3], character.direction]]
      angle = corner if corner
      return if !angle
      path = Art.path_for(character, angle, tag.deep_tracks)
      return if !path
      bike = (path[/_Bike\z/] != nil)
      ox = (player && bike) ? BIKE_X_OFFSET : WALK_X_OFFSET
      oy = (player && bike) ? BIKE_Y_OFFSET : WALK_Y_OFFSET
      @store[map.map_id].push(Track.new(map.map_id, prev[1], prev[2], path, ox, oy,
                                        System.uptime))
    end

    def excluded?(character)
      names = [character.character_name.to_s.downcase]
      names.push(character.name.to_s.downcase) if character.respond_to?(:name)
      return names.any? { |n| NO_TRACKS.include?(n) }
    end

    # Whether a visible follower is walking behind the player (so the follower
    # leaves the tracks instead of the player).
    def follower_leaves_tracks?
      return false if !$game_temp&.followers || !$PokemonGlobal || $PokemonGlobal.followers.empty?
      ret = false
      $game_temp.followers.each_follower do |event, follower|
        next if !event || event.transparent || ["", "nil"].include?(event.character_name)
        ret = true if !excluded?(event)
      end
      return ret
    end

    def resolve(path)
      @resolved[path] = !!pbResolveBitmap(path) if !@resolved.key?(path)
      return @resolved[path]
    end
  end

  #-----------------------------------------------------------------------------
  # Finding the graphic of a mark
  #-----------------------------------------------------------------------------
  module Art
    @bitmaps = {}

    class << self
      # Path of the graphic for a mark, or nil if there isn't one.
      #   deep      Tracks/<Angle>_Deep
      #   player    riding: Tracks/<Key>/<Angle>, Tracks/<Angle>_Ride
      #             bike:   Tracks/<Angle>_Bike
      #   events    bike:   Tracks/<Angle>_Bike (names in BIKE_TRACKS)
      #             Tracks/<graphic name>/<Angle>, Tracks/<event name>/<Angle>
      #   all       Tracks/<Angle>
      def path_for(character, angle, deep)
        candidates = []
        if deep
          candidates.push("#{angle}_Deep")
        elsif character == $game_player
          if pbRideMovesPlayer?
            rec = pbRideRecord
            candidates.push("#{rec[:key]}/#{angle}") if rec && rec[:key]
            candidates.push("#{angle}_Ride")
          elsif $PokemonGlobal.bicycle
            candidates.push("#{angle}_Bike")
          end
        else
          graphic = character.character_name.to_s
          name = character.respond_to?(:name) ? character.name.to_s : ""
          if BIKE_TRACKS.include?(graphic.downcase) || BIKE_TRACKS.include?(name.downcase)
            candidates.push("#{angle}_Bike")
          else
            candidates.push("#{graphic}/#{angle}") if graphic != ""
            candidates.push("#{name}/#{angle}") if name != ""
          end
        end
        candidates.push(angle)
        candidates.each do |candidate|
          path = TerrainTracks::FOLDER + candidate
          return path if TerrainTracks.resolve(path)
        end
        return nil
      end

      def bitmap_for(path)
        @bitmaps[path] ||= AnimatedBitmap.new(path).bitmap
        return @bitmaps[path]
      end
    end
  end
end

#===============================================================================
# The sprites of one map's marks (one per Spriteset_Map).
#===============================================================================
class Sprite_TerrainTracks

  def initialize(spriteset, viewport)
    @map = spriteset.map
    @viewport = viewport
    @sprites = {}.compare_by_identity
    @disposed = false
  end

  def dispose
    @sprites.each_value { |sprite| sprite.dispose }
    @sprites.clear
    @disposed = true
  end

  def update
    return if @disposed || !@map
    now = System.uptime
    TerrainTracks.prune(now)
    tracks = TerrainTracks.for_map(@map.map_id)
    live = {}.compare_by_identity
    tracks.each { |track| live[track] = true }
    @sprites.delete_if do |track, sprite|
      next false if live[track]
      sprite.dispose
      true
    end
    size_x = Game_Map::TILE_WIDTH
    size_y = Game_Map::TILE_HEIGHT
    tracks.each do |track|
      sprite = (@sprites[track] ||= create_sprite(track))
      x = (track.x * size_x) - (@map.display_x / Game_Map::X_SUBPIXELS).round + (size_x / 2) + track.ox
      y = (track.y * size_y) - (@map.display_y / Game_Map::Y_SUBPIXELS).round + (size_y / 2) + track.oy
      sprite.x = x
      sprite.y = y
      sprite.opacity = TerrainTracks.opacity_for(track, now)
      sprite.visible = x > -size_x && y > -size_y && x < Graphics.width + size_x && y < Graphics.height + size_y
    end
  end

  private

  def create_sprite(track)
    bitmap = TerrainTracks::Art.bitmap_for(track.path)
    sprite = Sprite.new(@viewport)
    sprite.bitmap = bitmap
    sprite.ox = bitmap.width / 2
    sprite.oy = bitmap.height / 2
    sprite.zoom_x = TilemapRenderer::ZOOM_X
    sprite.zoom_y = TilemapRenderer::ZOOM_Y
    sprite.z = 1
    return sprite
  end
end

#===============================================================================
# Spriteset_Map edit
#===============================================================================
class Spriteset_Map
  alias _terrainTracks_update update unless method_defined?(:_terrainTracks_update)
  alias _terrainTracks_dispose dispose unless method_defined?(:_terrainTracks_dispose)

  def update
    _terrainTracks_update
    @terrain_tracks&.update
  end

  def dispose
    @terrain_tracks&.dispose
    @terrain_tracks = nil
    _terrainTracks_dispose
  end
end

#===============================================================================
# Event handlers
#===============================================================================
EventHandlers.add(:on_new_spriteset_map, :terrain_tracks,
  proc { |spriteset, viewport|
    spriteset.instance_variable_set(:@terrain_tracks, Sprite_TerrainTracks.new(spriteset, viewport))
  }
)

# Called for every event, follower and the player when they finish a step.
EventHandlers.add(:on_step_taken, :terrain_tracks,
  proc { |event|
    next if !$scene.is_a?(Scene_Map)
    TerrainTracks.character_stepped(event)
  }
)

EventHandlers.add(:on_enter_map, :terrain_tracks,
  proc { |_old_map_id|
    TerrainTracks.map_changed
  }
)
