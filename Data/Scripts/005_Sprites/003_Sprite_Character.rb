#===============================================================================
#
#===============================================================================
class BushBitmap
  def initialize(bitmap, isTile, depth)
    @bitmaps  = []
    @bitmap   = bitmap
    @isTile   = isTile
    @isBitmap = @bitmap.is_a?(Bitmap)
    @depth    = depth
  end

  def dispose
    @bitmaps.each { |b| b&.dispose }
  end

  def bitmap
    thisBitmap = (@isBitmap) ? @bitmap : @bitmap.bitmap
    current = (@isBitmap) ? 0 : @bitmap.currentIndex
    if !@bitmaps[current]
      if @isTile
        @bitmaps[current] = pbBushDepthTile(thisBitmap, @depth)
      else
        @bitmaps[current] = pbBushDepthBitmap(thisBitmap, @depth)
      end
    end
    return @bitmaps[current]
  end

  def pbBushDepthBitmap(bitmap, depth)
    ret = Bitmap.new(bitmap.width, bitmap.height)
    charheight = ret.height / 4
    cy = charheight - depth
    4.times do |i|
      y = i * charheight
      ret.blt(0, y, bitmap, Rect.new(0, y, ret.width, cy)) if cy >= 0
      ret.blt(0, y + cy, bitmap, Rect.new(0, y + cy, ret.width, 2)) if cy + 2 >= 0
    end
    return ret
  end

  def pbBushDepthTile(bitmap, depth)
    ret = Bitmap.new(bitmap.width, bitmap.height)
    charheight = ret.height
    cy = charheight - depth - 2
    y = charheight
    if cy >= 0
      ret.blt(0, y, bitmap, Rect.new(0, y, ret.width, cy))
      ret.blt(0, y + cy, bitmap, Rect.new(0, y + cy, ret.width, 2), 170)
    end
    ret.blt(0, y + cy + 2, bitmap, Rect.new(0, y + cy + 2, ret.width, 2), 85) if cy + 2 >= 0
    return ret
  end
end

#===============================================================================
# An alternative sheet (standing, idle, or a pose like sliding on ice) that sits
# beside a character's walking sheet. It must have the same frame size and the
# same 4 rows (so the same total height) as the walking sheet, with any number
# of columns.
#===============================================================================
class CharsetExtraSheet
  attr_reader :frames

  def initialize(bitmap, frames)
    @bitmap = bitmap
    @frames = frames
    @bush   = nil
  end

  # The bitmap to put on the sprite, cut for tall grass when needed. The sprite
  # rebuilds its sheets whenever the bush depth changes, so the depth is fixed
  # for this object's lifetime.
  def current_bitmap(bush_depth)
    @bitmap.update
    return @bitmap.bitmap if bush_depth == 0
    @bush = BushBitmap.new(@bitmap, false, bush_depth) if !@bush
    return @bush.bitmap
  end

  def dispose
    @bush&.dispose
    @bush = nil
    @bitmap.dispose
  end
end

# Returns the number of frame columns in a walking sheet: 4 (stock) or 8
# (extended). A sheet always has 4 rows (down, left, right, up). A 4-column sheet
# of normal characters is taller than wide, and an 8-column sheet is wider than
# tall, so the sheet's width/height ratio tells them apart (see
# Settings::CHARSET_AUTO_DETECT_MIN_RATIO). Exceptions are in
# Settings::CHARSET_FRAME_OVERRIDES and Settings::CHARSET_FOLDER_FRAMES.
def pbCharsetFrames(name, width, height)
  down = name.to_s.downcase
  frames = nil
  Settings::CHARSET_FRAME_OVERRIDES.each do |key, value|
    frames = value if key.to_s.downcase == down
  end
  if frames.nil?
    Settings::CHARSET_FOLDER_FRAMES.each do |prefix, value|
      if down.start_with?(prefix.to_s.downcase)
        frames = value
        break
      end
    end
  end
  if frames.nil?
    frames = Settings::CHARSET_LEGACY_FRAMES
    if Settings::CHARSET_AUTO_DETECT && height > 0 &&
       (width.to_f / height) >= Settings::CHARSET_AUTO_DETECT_MIN_RATIO
      frames = Settings::CHARSET_WALK_FRAMES
    end
  end
  # A width that doesn't divide into the frames isn't an extended sheet
  return Settings::CHARSET_LEGACY_FRAMES if frames != Settings::CHARSET_LEGACY_FRAMES && (width % frames) != 0
  return frames
end

#===============================================================================
#
#===============================================================================
class Sprite_Character < RPG::Sprite
  attr_accessor :character

  def initialize(viewport, character = nil)
    super(viewport)
    @character = character
    @old_bush_depth = 0
    @spriteoffset = false
    if !character || character == $game_player || (character.name[/reflection/i] rescue false)
      @reflection = Sprite_Reflection.new(self, viewport)
    end
    @surfbase = Sprite_SurfBase.new(self, viewport) if character == $game_player
    self.zoom_x = TilemapRenderer::ZOOM_X
    self.zoom_y = TilemapRenderer::ZOOM_Y
    update
  end

  def dispose
    dispose_extra_sheets
    @soar_shadow&.bitmap&.dispose
    @soar_shadow&.dispose
    @soar_shadow = nil
    @bushbitmap&.dispose
    @bushbitmap = nil
    @charbitmap&.dispose
    @charbitmap = nil
    @reflection&.dispose
    @reflection = nil
    @surfbase&.dispose
    @surfbase = nil
    @character = nil
    super
  end

  #-----------------------------------------------------------------------------

  def visible=(value)
    super(value)
    @reflection.visible = value if @reflection
  end

  # Used by class Sprite_Reflection.
  def ground_y
    return @character.screen_y_ground
  end

  # Which column of the current sheet to show.
  #   * a pose (ledge hop, ice slide, spinning): the pose's frame;
  #   * idling: the current idle frame;
  #   * standing with a standing sheet: the pose chosen in the event editor (the
  #     sheet has just one column unless you draw several poses);
  #   * otherwise the character's walking pattern, kept within this sheet in case
  #     the graphic changed to one with fewer frames since it was set.
  def source_frame_x
    sheet = active_extra_sheet
    if sheet
      return @character.pose_frame(@terrain_pose, sheet.frames) if sheet.equal?(@pose_sheet)
      return idle_frame_index if sheet.equal?(@idle_sheet)
      return @character.original_pattern % sheet.frames
    end
    return @character.pattern % (@walk_frames || Settings::CHARSET_LEGACY_FRAMES)
  end

  def source_frame_y
    return (@character.direction - 2) / 2
  end

  def screen_x
    ret = @character.screen_x
    ret = ((ret - (Graphics.width / 2)) * TilemapRenderer::ZOOM_X) + (Graphics.width / 2) if TilemapRenderer::ZOOM_X != 1
    return ret
  end

  def screen_y
    ret = @character.screen_y
    ret = ((ret - (Graphics.height / 2)) * TilemapRenderer::ZOOM_Y) + (Graphics.height / 2) if TilemapRenderer::ZOOM_Y != 1
    return ret
  end

  def screen_z
    return @character.screen_z(@ch)
  end

  def bush_depth
    return @character.bush_depth
  end

  #-----------------------------------------------------------------------------

  def refresh_graphic
    return if @tile_id == @character.tile_id &&
              @character_name == @character.character_name &&
              @character_hue == @character.character_hue &&
              @old_bush_depth == @character.bush_depth
    @tile_id        = @character.tile_id
    @character_name = @character.character_name
    @character_hue  = @character.character_hue
    @old_bush_depth = @character.bush_depth
    @charbitmap&.dispose
    @charbitmap = nil
    @bushbitmap&.dispose
    @bushbitmap = nil
    if @tile_id >= TilemapRenderer::TILESET_START_ID
      set_tile_graphic
    elsif @character_name != ""
      set_charset_graphic
    else
      self.bitmap = nil
      @cw = 0
      @ch = 0
      @reflection&.update
    end
    @character.sprite_size = [@cw, @ch]
  end

  def set_tile_graphic
    @charbitmap = pbGetTileBitmap(@character.map.tileset_name, @tile_id,
                                  @character_hue, @character.width, @character.height)
    @charbitmapAnimated = false
    @spriteoffset = false
    @cw = Game_Map::TILE_WIDTH * @character.width
    @ch = Game_Map::TILE_HEIGHT * @character.height
    self.src_rect.set(0, 0, @cw, @ch)
    self.ox = @cw / 2
    self.oy = @ch
  end

  def set_charset_graphic
    @charbitmap = AnimatedBitmap.new(
      "Graphics/Characters/" + @character_name, @character_hue
    )
    RPG::Cache.retain("Graphics/Characters/", @character_name, @character_hue) if @character == $game_player
    @charbitmapAnimated = true
    @spriteoffset = @character_name[/offset/i]
    # Stock sheets have 4 frames per direction; extended walking sheets have 8
    @walk_frames = pbCharsetFrames(@character_name, @charbitmap.width, @charbitmap.height)
    @cw = @charbitmap.width / @walk_frames
    @ch = @charbitmap.height / 4
    self.ox = @cw / 2
    @character.frame_count = @walk_frames
    # Any extra sheets belonged to the previous charset
    dispose_extra_sheets
    @idle_checked = false
    @stand_sheet = load_extra_sheet(Settings::CHARSET_STAND_SUFFIX) if Settings::CHARSET_STAND_ENABLED
    @character.stand_sheet = !@stand_sheet.nil?
  end

  #-----------------------------------------------------------------------------

  def update
    return if @character.is_a?(Game_Event) && !@character.should_update?
    super
    refresh_graphic   # Check if it has changed, and changes it if so
    return if !@charbitmap
    @charbitmap.update if @charbitmapAnimated
    # Update graphic
    update_bitmap   # For bush bitmaps and animated charbitmaps
    update_charset_frame
    # Update position
    update_charset_offset
    self.x = screen_x
    self.y = screen_y
    self.z = screen_z
    # Update appearance
    update_visibility
    self.opacity = @character.opacity
    self.blend_type = @character.blend_type
    update_tone
    # Update extra animation
    start_pending_animation
    # Update child graphics
    update_child_graphics
    update_soar_shadow if @character && @character == $game_player
  end

  #-----------------------------------------------------------------------------

  private

  # Update animated bitmap, and alternate between bitmaps depending on whether
  # self has a bush depth (i.e. it makes the bottom few pixels transparent).
  def update_bitmap
    bushdepth = bush_depth
    # An idle, standing or pose sheet instead of the walking sheet
    sheet = active_extra_sheet
    if sheet
      self.bitmap = sheet.current_bitmap(bushdepth)
      return
    end
    if bushdepth == 0
      # Not in a bush, just update self's bitmap
      new_bitmap = (@charbitmapAnimated) ? @charbitmap.bitmap : @charbitmap
      self.bitmap = new_bitmap if bitmap != new_bitmap
      return
    end
    # Make and use a bush bitmap
    @bushbitmap = BushBitmap.new(@charbitmap, (@tile_id >= TilemapRenderer::TILESET_START_ID), bushdepth) if !@bushbitmap
    new_bitmap = @bushbitmap.bitmap
    self.bitmap = new_bitmap if bitmap != new_bitmap
  end

  def update_visibility
    self.visible = !@character.transparent
  end

  def update_charset_frame
    return if @tile_id > 0   # Is using a tile
    sx = source_frame_x * @cw
    sy = source_frame_y * @ch
    self.src_rect.set(sx, sy, @cw, @ch)
    self.oy = (@spriteoffset rescue false) ? @ch - 16 : @ch
  end

  def update_charset_offset
    return if @tile_id > 0   # Is using a tile
    self.oy -= @character.bob_height   # For the player when surfing/diving
  end

  def update_tone
    return if !self.visible
    if @character.is_a?(Game_Event) && @character.name[/regulartone/i]
      self.tone.set(0, 0, 0, 0)
      return
    end
    pbDayNightTint(self)
  end

  def start_pending_animation
    return if !@character.animation_id || @character.animation_id == 0
    animation = $data_animations[@character.animation_id]
    animation(animation, true, @character.animation_height || 3, @character.animation_regular_tone || false)
    @character.animation_id = 0
  end

  def update_child_graphics
    @reflection&.update
    @surfbase&.update
  end

  #-----------------------------------------------------------------------------
  # Extra sheets: poses (ledge hop, ice slide, spin), idle and standing
  #-----------------------------------------------------------------------------
  # The sheet that should be showing instead of the walking sheet, or nil.
  def active_extra_sheet
    return nil if !@charbitmap || @tile_id.to_i > 0
    sheet = pose_sheet
    return sheet if sheet
    if @character.idle_requested?
      if !@idle_checked
        @idle_checked = true
        @idle_sheet = load_extra_sheet(Settings::CHARSET_IDLE_SUFFIX)
      end
      return @idle_sheet if @idle_sheet
    end
    return @stand_sheet if @stand_sheet && @character.standing_still?
    return nil
  end

  # "<sheet>_hop", "<sheet>_slide" or "<sheet>_spin" while the player is in that
  # pose, where <sheet> is the charset in use at the time (so a bike or ride
  # sheet can have its own). Without such a sheet nothing changes.
  def pose_sheet
    return nil if !@character.respond_to?(:terrain_pose)
    pose = @character.terrain_pose
    return nil if pose.nil?
    @pose_sheets ||= {}
    if !@pose_sheets.key?(pose)
      suffix = Settings::TERRAIN_POSE_SUFFIXES[pose]
      @pose_sheets[pose] = (suffix) ? load_extra_sheet(suffix) : nil
    end
    @terrain_pose = pose
    @pose_sheet = @pose_sheets[pose]
    return @pose_sheet
  end

  def idle_frame_index
    elapsed = System.uptime - @character.idle_start_time
    return (elapsed / Settings::CHARSET_IDLE_FRAME_TIME).floor % @idle_sheet.frames
  end

  # Loads "<walking sheet name><suffix>" if it exists and fits the walking sheet.
  # Returns a CharsetExtraSheet, or nil.
  def load_extra_sheet(suffix)
    name = @character_name + suffix
    return nil if !pbResolveBitmap("Graphics/Characters/" + name)
    bitmap = AnimatedBitmap.new("Graphics/Characters/" + name, @character_hue)
    if @cw.to_i <= 0 || bitmap.height != @charbitmap.height || (bitmap.width % @cw) != 0
      # Doesn't fit the walking sheet (same height, a whole number of frames wide)
      bitmap.dispose
      return nil
    end
    return CharsetExtraSheet.new(bitmap, bitmap.width / @cw)
  end

  def dispose_extra_sheets
    @idle_sheet&.dispose
    @idle_sheet = nil
    @stand_sheet&.dispose
    @stand_sheet = nil
    @pose_sheets&.each_value { |sheet| sheet&.dispose }
    @pose_sheets = nil
    @pose_sheet = nil
  end

  #-----------------------------------------------------------------------------
  # The player's ground shadow while soaring
  #-----------------------------------------------------------------------------
  def update_soar_shadow
    lift = @character.soar_lift
    if lift <= 0
      @soar_shadow.visible = false if @soar_shadow
      return
    end
    create_soar_shadow if !@soar_shadow || @soar_shadow.disposed?
    ground_y = @character.screen_y_ground
    if TilemapRenderer::ZOOM_Y != 1
      ground_y = ((ground_y - (Graphics.height / 2)) * TilemapRenderer::ZOOM_Y) + (Graphics.height / 2)
    end
    @soar_shadow.visible = true
    @soar_shadow.x = self.x
    @soar_shadow.y = ground_y - (Settings::SOAR_SHADOW_HEIGHT / 2) - 2
    @soar_shadow.z = 997
    @soar_shadow.zoom_x = TilemapRenderer::ZOOM_X
    @soar_shadow.zoom_y = TilemapRenderer::ZOOM_Y
    # Fades in as the player rises
    fraction = [lift / Settings::SOAR_HEIGHT.to_f, 1.0].min
    @soar_shadow.opacity = (Settings::SOAR_SHADOW_OPACITY * fraction).round
  end

  def create_soar_shadow
    w = Settings::SOAR_SHADOW_WIDTH
    h = Settings::SOAR_SHADOW_HEIGHT
    bmp = Bitmap.new(w, h)
    h.times do |row|
      dy = ((row + 0.5) - (h / 2.0)) / (h / 2.0)
      half = Math.sqrt([1.0 - (dy * dy), 0.0].max) * (w / 2.0)
      bmp.fill_rect((w / 2.0 - half).round, row, (half * 2).round, 1, Color.new(0, 0, 0, 255))
    end
    @soar_shadow = Sprite.new(self.viewport)
    @soar_shadow.bitmap = bmp
    @soar_shadow.ox = w / 2
    @soar_shadow.oy = h / 2
  end
end
