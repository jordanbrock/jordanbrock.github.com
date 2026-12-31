# Arranges an album's photos as a gapless mosaic of mixed tile sizes, on a grid
# of square units. A pure function of the photos' ratios (width / height), so
# the build can publish fixed positions and the browser has nothing to work out.
module Mosaic
  Tile = Data.define(:x, :y, :w, :h) # in units, from 0
  Layout = Data.define(:tiles, :height)

  WIDE = 12 # columns on wide screens (see .mosaic in site.css)
  SLIM = 6  # columns on narrow ones
  MIN_SHOWN = 0.74 # least share of a photo its tile may show
  LOOSE_SHOWN = 0.6 # the same, when nothing fits at MIN_SHOWN
  MIN_WIDTH = 2
  MAX_HEIGHT = 9
  LARGE_EVERY = 5
  AREAS = { WIDE => { small: 11, large: 30 }, SLIM => { small: 7, large: 24 } }.freeze # wanted, in square units
  BEAM = 3000 # partial arrangements kept after each photo
  MAX_STEP = 9 # a skyline more uneven than this is hard to finish

  # Scoring: lower is better.
  CROP_COST = 5
  AREA_COST = 1.3
  STEP_COST = 2
  REPEAT_COST = 0.35

  # The photos in order, one tile each. large: indexes of photos to favour with
  # a big tile. Never fails: if nothing fits it gives up on large tiles, then
  # crops more, then arranges the album as two halves, one above the other.
  def self.arrange(ratios, cols:, large: [])
    pack(ratios, cols, large, MIN_SHOWN) || pack(ratios, cols, [], MIN_SHOWN) ||
      pack(ratios, cols, [], LOOSE_SHOWN) || halves(ratios, cols, large)
  end

  # Every fifth photo from the first; not the last, which has to fill whatever
  # gap is left.
  def self.default_large(count) = (0...count - 1).step(LARGE_EVERY).to_a

  # The share of a photo visible in a tile, which it covers completely.
  def self.shown(ratio, tile)
    shape = tile.w.fdiv(tile.h)
    [shape / ratio, ratio / shape].min
  end

  # The sizes attribute for a photo in a mosaic of the given CSS width. A photo
  # cropped at the sides is drawn wider than its tile.
  def self.sizes(ratio, wide:, slim:, width:)
    part = ->(tile, cols) { "calc(#{width} * #{([tile.w, tile.h * ratio].max.to_f / cols).round(3)})" }
    "(min-width: 44rem) #{part.(wide, WIDE)}, #{part.(slim, SLIM)}"
  end

  # Beam search. Each photo goes in the highest, then leftmost, gap, so order
  # is kept and holes can't occur. A state is a skyline (the height filled so
  # far in each column) with the cheapest way found to reach it. Returns nil if
  # no arrangement has a flat bottom.
  def self.pack(ratios, cols, large, min_shown)
    states = { [0] * cols => [0.0, []] }
    ratios.each_with_index do |ratio, i|
      options = options_for(ratio, cols, AREAS.fetch(cols)[large.include?(i) ? :large : :small], min_shown)
      states = cheapest(place(states, options))
    end
    flat = states.select { |skyline, _| skyline.uniq.one? }
    return if flat.empty?

    skyline, (_, tiles) = flat.min_by { |_, (cost, _)| cost }
    Layout.new(tiles:, height: skyline.first)
  end

  # [w, h, cost] for each tile shape that shows enough of the photo.
  def self.options_for(ratio, cols, area, min_shown)
    (MIN_WIDTH..cols).to_a.product((1..MAX_HEIGHT).to_a).filter_map do |w, h|
      shown = shown(ratio, Tile.new(x: 0, y: 0, w:, h:))
      next if shown < min_shown

      [w, h, (1 - shown) * CROP_COST + Math.log((w * h).fdiv(area)).abs * AREA_COST]
    end
  end

  # Every state with every tile that fits its first gap added.
  def self.place(states, options)
    states.each_with_object({}) do |(skyline, (cost, tiles)), placed|
      y = skyline.min
      x = skyline.index(y)
      gap = skyline.drop(x).take_while { _1 == y }.size
      options.each do |w, h, tile_cost|
        next if w > gap || (gap - w).between?(1, MIN_WIDTH - 1) # too wide, or leaves a sliver

        filled = skyline.dup.fill(y + h, x, w)
        total = cost + tile_cost
        total += STEP_COST if filled.max - filled.min > MAX_STEP
        total += REPEAT_COST if tiles.last && tiles.last.w == w && tiles.last.h == h
        next if placed[filled] && placed[filled].first <= total

        placed[filled] = [total, tiles + [Tile.new(x:, y:, w:, h:)]]
      end
    end
  end

  # Ties are broken by order found, so the same album always looks the same.
  def self.cheapest(states)
    states.each_with_index.min_by(BEAM) { |(_, (cost, _)), found| [cost, found] }.to_h(&:first)
  end

  # Two flat-bottomed mosaics, one above the other, are still gapless. A photo
  # on its own that fits no tile shape gets the full width.
  def self.halves(ratios, cols, large)
    return full_width(ratios.first, cols) if ratios.one?

    half = ratios.size / 2
    top = arrange(ratios.first(half), cols:, large: large.select { _1 < half })
    bottom = arrange(ratios.drop(half), cols:, large: large.select { _1 >= half }.map { _1 - half })
    Layout.new(tiles: top.tiles + bottom.tiles.map { _1.with(y: _1.y + top.height) }, height: top.height + bottom.height)
  end

  def self.full_width(ratio, cols)
    tile = Tile.new(x: 0, y: 0, w: cols, h: [(cols / ratio).round, 1].max)
    Layout.new(tiles: [tile], height: tile.h)
  end
  private_class_method :pack, :options_for, :place, :cheapest, :halves, :full_width
end
