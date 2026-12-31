require "minitest/autorun"
require_relative "../plugins/mosaic"

class TestMosaic < Minitest::Test
  RATIOS = [2 / 3r, 2 / 3r, 2 / 3r, 1.5, 1.5, 1.5, 4 / 3r, 0.75, 1, 16 / 9r, 2.39].map(&:to_f)

  # Every cell of the cols x height grid is covered by exactly one tile.
  def assert_gapless(layout, cols)
    cells = layout.tiles.flat_map { |t| (t.x...t.x + t.w).to_a.product((t.y...t.y + t.h).to_a) }
    assert_equal (0...cols).to_a.product((0...layout.height).to_a).sort, cells.sort
  end

  def test_every_album_size_is_gapless_and_barely_cropped_on_wide_screens = check_every_size(12)
  def test_every_album_size_is_gapless_and_barely_cropped_on_narrow_screens = check_every_size(6)

  def check_every_size(cols)
    random = Random.new(1)
    (2..25).each do |n|
      ratios = Array.new(n) { RATIOS.sample(random:) }
      layout = Mosaic.arrange(ratios, cols:, large: Mosaic.default_large(n))
      assert_equal n, layout.tiles.size
      assert_gapless layout, cols
      assert layout.tiles.all? { _1.w >= 2 }
      ratios.zip(layout.tiles) { |r, t| assert_operator Mosaic.shown(r, t), :>=, Mosaic::MIN_SHOWN }
      assert layout.tiles.any? { _1.w < cols }, "#{n} photos were just stacked" if n > 4
    end
  end

  def test_awkward_albums_are_still_gapless
    [[2.39] * 7, [2 / 3.0] * 7, [6.0, 0.2, 6.0], [0.1], [10.0]].each do |ratios|
      [12, 6].each { |cols| assert_gapless Mosaic.arrange(ratios, cols:, large: [ratios.size - 1]), cols }
    end
  end

  # Everyday photos and one panorama, for which no single arrangement works.
  def test_an_album_that_cannot_be_packed_whole_is_still_a_mosaic
    p, l = 2 / 3.0, 1.5
    ratios = [4 / 3.0, l, p, p, l, p, p, 4 / 3.0, p, l, l, p, l, p, 2.39, p, p, l, p, l, 1.0, 1.0, p, p, p]
    layout = Mosaic.arrange(ratios, cols: 12, large: Mosaic.default_large(25))
    assert_gapless layout, 12
    assert_equal 25, layout.tiles.size
    assert_operator layout.height, :<, 50
    ratios.zip(layout.tiles) { |r, t| assert_operator Mosaic.shown(r, t), :>=, 0.6 }
  end

  def test_photos_stay_in_order # each tile starts no higher than the one before
    ys = Mosaic.arrange([1.5, 0.67, 1.5, 1.5, 0.67, 0.67, 1.5], cols: 12, large: [0]).tiles.map(&:y)
    assert_equal ys.sort, ys
  end

  def test_a_large_photo_gets_a_bigger_tile
    area = ->(large) { Mosaic.arrange([1.5] * 8, cols: 12, large:).tiles[3].then { _1.w * _1.h } }
    assert_operator area.([3]), :>, area.([])
  end

  def test_same_input_same_layout
    ratios = [1.5, 0.67, 1.0, 1.5, 0.67]
    assert_equal Mosaic.arrange(ratios, cols: 12, large: [0]), Mosaic.arrange(ratios, cols: 12, large: [0])
  end

  def test_sizes_allow_for_a_cropped_photo_being_wider_than_its_tile
    square = Mosaic::Tile.new(x: 0, y: 0, w: 4, h: 4)
    full = Mosaic::Tile.new(x: 0, y: 0, w: 6, h: 4)
    assert_equal "(min-width: 44rem) calc(W * 0.5), calc(W * 1.0)", Mosaic.sizes(1.5, wide: square, slim: full, width: "W")
  end

  def test_default_large_is_every_fifth_but_never_the_last
    assert_equal [0], Mosaic.default_large(6)
    assert_equal [0, 5], Mosaic.default_large(7)
    assert_equal [0, 5, 10], Mosaic.default_large(12)
    assert_equal [], Mosaic.default_large(1)
  end
end
