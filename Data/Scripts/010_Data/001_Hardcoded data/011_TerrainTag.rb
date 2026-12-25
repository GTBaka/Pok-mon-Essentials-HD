#===============================================================================
#
#===============================================================================
module GameData
  class TerrainTag
    attr_reader :id
    attr_reader :id_number
    attr_reader :real_name
    attr_reader :can_surf
    attr_reader :waterfall   # The main part only, not the crest
    attr_reader :waterfall_crest
    attr_reader :can_fish
    attr_reader :can_dive
    attr_reader :deep_bush
    attr_reader :shows_grass_rustle
    attr_reader :shows_tall_grass_rustle
    attr_reader :shows_water_ripple
    attr_reader :show_tracks
    attr_reader :deep_tracks
    attr_reader :wild_encounters
    attr_reader :double_wild_encounters
    attr_reader :battle_environment
    attr_reader :ledge
    attr_reader :ice
    attr_reader :water_current
    attr_reader :force_direction
    attr_reader :bridge
    attr_reader :shows_reflections
    attr_reader :must_walk
    attr_reader :must_walk_or_run
    attr_reader :ignore_passability

    DATA = {}

    extend ClassMethods
    include InstanceMethods

    # @param other [Symbol, self, String, Integer]
    # @return [self]
    def self.try_get(other)
      return self.get(:None) if other.nil?
      validate other => [Symbol, self, String, Integer]
      return other if other.is_a?(self)
      other = other.to_sym if other.is_a?(String)
      return (self::DATA.has_key?(other)) ? self::DATA[other] : self.get(:None)
    end

    def self.load; end
    def self.save; end

    #---------------------------------------------------------------------------

    def initialize(hash)
      @id                      = hash[:id]
      @id_number               = hash[:id_number]
      @real_name               = hash[:id].to_s                 || "Unnamed"
      @can_surf                = hash[:can_surf]                || false
      @waterfall               = hash[:waterfall]               || false
      @waterfall_crest         = hash[:waterfall_crest]         || false
      @can_fish                = hash[:can_fish]                || false
      @can_dive                = hash[:can_dive]                || false
      @deep_bush               = hash[:deep_bush]               || false
      @shows_grass_rustle      = hash[:shows_grass_rustle]      || false
      @shows_tall_grass_rustle = hash[:shows_tall_grass_rustle] || false
      @shows_water_ripple      = hash[:shows_water_ripple]      || false
      @show_tracks             = hash[:show_tracks]             || false
      @deep_tracks             = hash[:deep_tracks]             || false
      @wild_encounters         = hash[:wild_encounters]         || false
      @double_wild_encounters  = hash[:double_wild_encounters]  || false
      @battle_environment      = hash[:battle_environment]
      @ledge                   = hash[:ledge]                   || false
      @ice                     = hash[:ice]                     || false
      @water_current           = hash[:water_current]           || false
      @force_direction         = hash[:force_direction]
      @bridge                  = hash[:bridge]                  || false
      @shows_reflections       = hash[:shows_reflections]       || false
      @must_walk               = hash[:must_walk]               || false
      @must_walk_or_run        = hash[:must_walk_or_run]        || false
      @ignore_passability      = hash[:ignore_passability]      || false
    end

    alias name real_name

    def can_surf_freely
      return @can_surf && !@waterfall && !@waterfall_crest
    end
  end
end

#===============================================================================
#
#===============================================================================

GameData::TerrainTag.register({
  :id                      => :None,
  :id_number               => 0
})

GameData::TerrainTag.register({
  :id                      => :Ledge,
  :id_number               => 1,
  :ledge                   => true
})

GameData::TerrainTag.register({
  :id                      => :Grass,
  :id_number               => 2,
  :wild_encounters         => :Grass,
  :shows_grass_rustle      => true,
  :battle_environment      => :Grass
})

GameData::TerrainTag.register({
  :id                      => :Sand,
  :id_number               => 3,
  :battle_environment      => :Sand,
  :show_tracks             => true
})

GameData::TerrainTag.register({
  :id                      => :Rock,
  :id_number               => 4,
  :battle_environment      => :Rock
})

GameData::TerrainTag.register({
  :id                      => :DeepWater,
  :id_number               => 5,
  :wild_encounters         => :Water,
  :can_surf                => true,
  :can_fish                => true,
  :can_dive                => true,
  :battle_environment      => :MovingWater
})

GameData::TerrainTag.register({
  :id                      => :StillWater,
  :id_number               => 6,
  :wild_encounters         => :Water,
  :can_surf                => true,
  :can_fish                => true,
  :battle_environment      => :StillWater,
  :shows_reflections       => true,
  :shows_water_ripple      => true
})

GameData::TerrainTag.register({
  :id                      => :Water,
  :id_number               => 7,
  :wild_encounters         => :Water,
  :can_surf                => true,
  :can_fish                => true,
  :battle_environment      => :MovingWater
})

GameData::TerrainTag.register({
  :id                      => :Waterfall,
  :id_number               => 8,
  :can_surf                => true,
  :waterfall               => true
})

GameData::TerrainTag.register({
  :id                      => :WaterfallCrest,
  :id_number               => 9,
  :can_surf                => true,
  :can_fish                => true,
  :waterfall_crest         => true
})

GameData::TerrainTag.register({
  :id                      => :TallGrass,
  :id_number               => 10,
  :wild_encounters         => :Grass,
  :deep_bush               => true,
  :shows_tall_grass_rustle => true,
  :double_wild_encounters => true,
  :battle_environment      => :TallGrass,
  :must_walk               => true
})

GameData::TerrainTag.register({
  :id                      => :UnderwaterGrass,
  :id_number               => 11,
  :wild_encounters         => :Grass
})

GameData::TerrainTag.register({
  :id                      => :Ice,
  :id_number               => 12,
  :battle_environment      => :Ice,
  :ice                     => true,
  :must_walk_or_run        => true
})

GameData::TerrainTag.register({
  :id                      => :Neutral,
  :id_number               => 13,
  :ignore_passability      => true
})

# NOTE: This is referenced by ID in the :pick_up_soot proc added to
#       EventHandlers. It adds soot to the Soot Sack if the player walks over
#       one of these tiles.
GameData::TerrainTag.register({
  :id                      => :SootGrass,
  :id_number               => 14,
  :wild_encounters         => :Grass,
  :shows_grass_rustle      => true,
  :battle_environment      => :Grass
})

GameData::TerrainTag.register({
  :id                      => :Bridge,
  :id_number               => 15,
  :bridge                  => true
})

GameData::TerrainTag.register({
  :id                      => :Puddle,
  :id_number               => 16,
  :battle_environment      => :Puddle,
  :shows_reflections       => true,
  :shows_water_ripple      => true
})

GameData::TerrainTag.register({
  :id                      => :NoEffect,
  :id_number               => 17
})

GameData::TerrainTag.register({
  :id                      => :WaterCurrentUp,
  :id_number               => 18,
  :can_surf                => true,
  :water_current           => true,
  :force_direction         => :up
})

GameData::TerrainTag.register({
  :id                      => :WaterCurrentDown,
  :id_number               => 19,
  :can_surf                => true,
  :water_current           => true,
  :force_direction         => :down
})

GameData::TerrainTag.register({
  :id                      => :WaterCurrentLeft,
  :id_number               => 20,
  :can_surf                => true,
  :water_current           => true,
  :force_direction         => :left
})

GameData::TerrainTag.register({
  :id                      => :WaterCurrentRight,
  :id_number               => 21,
  :can_surf                => true,
  :water_current           => true,
  :force_direction         => :right
})

GameData::TerrainTag.register({
  :id                      => :Flower,
  :id_number               => 22,
  :battle_environment      => :Grass,
  :wild_encounters         => :Flower
})

GameData::TerrainTag.register({
  :id                      => :RedFlower,
  :id_number               => 23,
  :battle_environment      => :Grass,
  :wild_encounters         => :Flower
})

GameData::TerrainTag.register({
  :id                      => :PinkFlower,
  :id_number               => 24,
  :battle_environment      => :Grass,
  :wild_encounters         => :Flower
})

GameData::TerrainTag.register({
  :id                      => :OrangeFlower,
  :id_number               => 25,
  :battle_environment      => :Grass,
  :wild_encounters         => :Flower
})

GameData::TerrainTag.register({
  :id                      => :YellowFlower,
  :id_number               => 26,
  :battle_environment      => :Grass,
  :wild_encounters         => :Flower
})

GameData::TerrainTag.register({
  :id                      => :PurpleFlower,
  :id_number               => 27,
  :battle_environment      => :Grass,
  :wild_encounters         => :Flower
})

GameData::TerrainTag.register({
  :id                      => :BlueFlower,
  :id_number               => 28,
  :battle_environment      => :Grass,
  :wild_encounters         => :Flower
})

GameData::TerrainTag.register({
  :id                      => :WhiteFlower,
  :id_number               => 29,
  :battle_environment      => :Grass,
  :wild_encounters         => :Flower
})

GameData::TerrainTag.register({
  :id                      => :GrassAlt,
  :id_number               => 30,
  :wild_encounters         => :GrassAlt,
  :shows_grass_rustle      => true,
  :battle_environment      => :Grass
})

GameData::TerrainTag.register({
  :id                      => :Desert,
  :id_number               => 31,
  :wild_encounters         => :Sand,
  :battle_environment      => :Sand,
  :show_tracks             => true
})

GameData::TerrainTag.register({
  :id                      => :Beach,
  :id_number               => 32,
  :wild_encounters         => :Sand,
  :battle_environment      => :Sand,
  :show_tracks             => true
})

GameData::TerrainTag.register({
  :id                      => :RedSand,
  :id_number               => 33,
  :wild_encounters         => :Sand,
  :battle_environment      => :Sand,
  :show_tracks             => true
})

GameData::TerrainTag.register({
  :id                      => :Shore,
  :id_number               => 34,
  :wild_encounters         => :Shore,
  :battle_environment      => :Sand
})

GameData::TerrainTag.register({
  :id                      => :River,
  :id_number               => 35,
  :wild_encounters         => :River,
  :can_surf                => true,
  :can_fish                => true,
  :battle_environment      => :MovingWater,
  :shows_reflections       => true,
  :shows_water_ripple      => true
})

GameData::TerrainTag.register({
  :id                      => :Pond,
  :id_number               => 36,
  :wild_encounters         => :Pond,
  :can_surf                => true,
  :can_fish                => true,
  :battle_environment      => :StillWater,
  :shows_reflections       => true,
  :shows_water_ripple      => true
})

GameData::TerrainTag.register({
  :id                      => :Swamp,
  :id_number               => 37,
  :wild_encounters         => :Swamp,
  :can_surf                => true,
  :can_fish                => true,
  :battle_environment      => :StillWater,
  :shows_water_ripple      => true
})

GameData::TerrainTag.register({
  :id                      => :UnderwaterTallGrass,
  :id_number               => 38,
  :wild_encounters         => :Grass,
  :deep_bush               => true,
  :shows_tall_grass_rustle => true,
  :double_wild_encounters => true,
  :must_walk               => true
})

GameData::TerrainTag.register({
  :id                     => :Snow,
  :id_number              => 39,
  :battle_environment     => :Snow,
  :show_tracks            => true
})

GameData::TerrainTag.register({
  :id                     => :DeepSnow,
  :id_number              => 40,
  :battle_environment     => :Snow,
  :show_tracks            => true,
  :deep_tracks            => true
})

GameData::TerrainTag.register({
  :id                      => :SnowGrass,
  :id_number               => 41,
  :wild_encounters         => :SnowGrass,
  :shows_grass_rustle      => true,
  :battle_environment      => :Grass
})

GameData::TerrainTag.register({
  :id                     => :SnowPile,
  :id_number              => 42,
  :battle_environment     => :Snow
})

GameData::TerrainTag.register({
  :id                     => :ThinIce,
  :id_number              => 43,
  :battle_environment     => :Ice
})

GameData::TerrainTag.register({
  :id                     => :CrackedIce,
  :id_number              => 44,
  :battle_environment     => :Ice
})

GameData::TerrainTag.register({
  :id                     => :Leaves,
  :id_number              => 45
})

GameData::TerrainTag.register({
  :id                     => :LeafPile,
  :id_number              => 46
})

GameData::TerrainTag.register({
  :id                     => :Dandelion,
  :id_number              => 47
})

GameData::TerrainTag.register({
  :id                     => :Wood,
  :id_number              => 48
})

GameData::TerrainTag.register({
  :id                     => :WoodenPlanks,
  :id_number              => 49
})

GameData::TerrainTag.register({
  :id                     => :Dirt,
  :id_number              => 50
})

GameData::TerrainTag.register({
  :id                     => :Mud,
  :id_number              => 51,
  :show_tracks            => true
})

GameData::TerrainTag.register({
  :id                     => :Marsh,
  :id_number              => 52,
  :show_tracks            => true,
  :deep_tracks            => true
})

GameData::TerrainTag.register({
  :id                     => :DeepSand,
  :id_number              => 53,
  :show_tracks            => true,
  :deep_tracks            => true
})

GameData::TerrainTag.register({
  :id                     => :RockClimb,
  :id_number              => 54
})

GameData::TerrainTag.register({
  :id                     => :Stone,
  :id_number              => 55
})

GameData::TerrainTag.register({
  :id                     => :Gravel,
  :id_number              => 56
})

GameData::TerrainTag.register({
  :id                     => :Asphalt,
  :id_number              => 57
})

GameData::TerrainTag.register({
  :id                     => :Glass,
  :id_number              => 58
})

GameData::TerrainTag.register({
  :id                     => :Crystal,
  :id_number              => 59
})

GameData::TerrainTag.register({
  :id                     => :Coal,
  :id_number              => 60
})

GameData::TerrainTag.register({
  :id                     => :Cloud,
  :id_number              => 61
})

GameData::TerrainTag.register({
  :id                     => :Lava,
  :id_number              => 62
})

GameData::TerrainTag.register({
  :id                     => :NoSoar,
  :id_number              => 63
})
