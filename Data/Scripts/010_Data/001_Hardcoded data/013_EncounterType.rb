#===============================================================================
#
#===============================================================================
module GameData
  class EncounterType
    attr_reader :id
    attr_reader :real_name
    attr_reader :type   # :land, :cave, :water, :fishing, :contest, :none
    attr_reader :trigger_chance

    DATA = {}

    extend ClassMethodsSymbols
    include InstanceMethods

    def self.load; end
    def self.save; end

    #---------------------------------------------------------------------------

    def initialize(hash)
      @id             = hash[:id]
      @real_name      = hash[:id].to_s        || "Unnamed"
      @type           = hash[:type]           || :none
      @trigger_chance = hash[:trigger_chance] || 0
    end

    alias name real_name
  end
end

#===============================================================================
#
#===============================================================================

GameData::EncounterType.register({
  :id             => :Grass,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassDay,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassNight,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassMorning,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassAfternoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassEvening,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassDawn,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassNoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassDusk,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassMidnight,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :PokeRadar,
  :type           => :land,
  :trigger_chance => 20
})

GameData::EncounterType.register({
  :id             => :Cave,
  :type           => :cave,
  :trigger_chance => 5
})

GameData::EncounterType.register({
  :id             => :CaveDay,
  :type           => :cave,
  :trigger_chance => 5
})

GameData::EncounterType.register({
  :id             => :CaveNight,
  :type           => :cave,
  :trigger_chance => 5
})

GameData::EncounterType.register({
  :id             => :CaveMorning,
  :type           => :cave,
  :trigger_chance => 5
})

GameData::EncounterType.register({
  :id             => :CaveAfternoon,
  :type           => :cave,
  :trigger_chance => 5
})

GameData::EncounterType.register({
  :id             => :CaveEvening,
  :type           => :cave,
  :trigger_chance => 5
})

GameData::EncounterType.register({
  :id             => :CaveDawn,
  :type           => :cave,
  :trigger_chance => 5
})

GameData::EncounterType.register({
  :id             => :CaveNoon,
  :type           => :cave,
  :trigger_chance => 5
})

GameData::EncounterType.register({
  :id             => :CaveDusk,
  :type           => :cave,
  :trigger_chance => 5
})

GameData::EncounterType.register({
  :id             => :CaveMidnight,
  :type           => :cave,
  :trigger_chance => 5
})

# Encounters for the Flower terrain tag
GameData::EncounterType.register({
  :id             => :Flower,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :FlowerDay,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :FlowerNight,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :FlowerMorning,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :FlowerAfternoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :FlowerEvening,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :FlowerDawn,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :FlowerNoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :FlowerDusk,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :FlowerMidnight,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassAlt,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassAltDay,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassAltNight,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassAltMorning,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassAltAfternoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassAltEvening,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassAltDawn,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassAltNoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassAltDusk,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :GrassAltMidnight,
  :type           => :land,
  :trigger_chance => 21
})

# Encounters for the Sand terrain tag
GameData::EncounterType.register({
  :id             => :Sand,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SandDay,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SandNight,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SandMorning,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SandAfternoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SandEvening,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SandDawn,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SandNoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SandDusk,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SandMidnight,
  :type           => :land,
  :trigger_chance => 21
})

# Encounters for the Shore terrain tag
GameData::EncounterType.register({
  :id             => :Shore,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :ShoreDay,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :ShoreNight,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :ShoreMorning,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :ShoreAfternoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :ShoreEvening,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :ShoreDawn,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :ShoreNoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :ShoreDusk,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :ShoreMidnight,
  :type           => :land,
  :trigger_chance => 21
})

# Encounters for the SnowGrass terrain tag
GameData::EncounterType.register({
  :id             => :SnowGrass,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SnowGrassDay,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SnowGrassNight,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SnowGrassMorning,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SnowGrassAfternoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SnowGrassEvening,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SnowGrassDawn,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SnowGrassNoon,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SnowGrassDusk,
  :type           => :land,
  :trigger_chance => 21
})

GameData::EncounterType.register({
  :id             => :SnowGrassMidnight,
  :type           => :land,
  :trigger_chance => 21
})

# Encounters for the River terrain tag
GameData::EncounterType.register({
  :id             => :River,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :RiverDay,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :RiverNight,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :RiverMorning,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :RiverAfternoon,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :RiverEvening,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :RiverDawn,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :RiverNoon,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :RiverDusk,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :RiverMidnight,
  :type           => :water,
  :trigger_chance => 2
})

# Encounters for the Pond terrain tag
GameData::EncounterType.register({
  :id             => :Pond,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :PondDay,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :PondNight,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :PondMorning,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :PondAfternoon,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :PondEvening,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :PondDawn,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :PondNoon,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :PondDusk,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :PondMidnight,
  :type           => :water,
  :trigger_chance => 2
})

# Encounters for the Swamp terrain tag
GameData::EncounterType.register({
  :id             => :Swamp,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :SwampDay,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :SwampNight,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :SwampMorning,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :SwampAfternoon,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :SwampEvening,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :SwampDawn,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :SwampNoon,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :SwampDusk,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :SwampMidnight,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :Water,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :WaterDay,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :WaterNight,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :WaterMorning,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :WaterAfternoon,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :WaterEvening,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :WaterDawn,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :WaterNoon,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :WaterDusk,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :WaterMidnight,
  :type           => :water,
  :trigger_chance => 2
})

GameData::EncounterType.register({
  :id             => :OldRod,
  :type           => :fishing
})

GameData::EncounterType.register({
  :id             => :GoodRod,
  :type           => :fishing
})

GameData::EncounterType.register({
  :id             => :SuperRod,
  :type           => :fishing
})

GameData::EncounterType.register({
  :id             => :RockSmash,
  :type           => :none,
  :trigger_chance => 50
})

GameData::EncounterType.register({
  :id             => :HeadbuttLow,
  :type           => :none
})

GameData::EncounterType.register({
  :id             => :HeadbuttHigh,
  :type           => :none
})

GameData::EncounterType.register({
  :id             => :BugContest,
  :type           => :contest,
  :trigger_chance => 21
})

#===============================================================================
# Weather versions of the tables above: <Base><Time><Weather> (e.g. GrassDayRain,
# SandNightFog) and <Base><Weather> (e.g. RiverSnow).
#   Clear = no weather        Sun = Sun          Rain = Rain, HeavyRain, Storm
#   Snow = Snow, Blizzard     Sandstorm          Overcast
#   Fog                       Wind = StrongWinds Shadow = ShadowyAura
#===============================================================================
[:Grass, :Water, :Flower, :GrassAlt, :Sand, :Shore, :SnowGrass, :River, :Pond, :Swamp].each do |base|
  base_data = GameData::EncounterType.get(base)
  ["", "Day", "Night", "Morning", "Afternoon", "Evening", "Dawn", "Noon", "Dusk", "Midnight"].each do |time|
    ["Clear", "Sun", "Rain", "Snow", "Sandstorm", "Overcast", "Fog", "Wind", "Shadow"].each do |weather|
      GameData::EncounterType.register({
        :id             => (base.to_s + time + weather).to_sym,
        :type           => base_data.type,
        :trigger_chance => base_data.trigger_chance
      })
    end
  end
end
