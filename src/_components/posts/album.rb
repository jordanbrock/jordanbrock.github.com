module Posts
  # An album, as a mosaic: in the stream, its first STREAM_COUNT photos (the
  # last showing "+N" for the rest); on its page, every photo. An album of one
  # photo just shows the photo.
  class Album < Bridgetown::Component
    STREAM_COUNT = 5
    # The mosaic's width as CSS: .mosaic--page, and .wrap's contents.
    PAGE_WIDTH = "min(100vw - 1.5rem, 84rem)".freeze
    STREAM_WIDTH = "min(100vw - 2.5rem, 53.5rem)".freeze

    def initialize(resource:, mode:)
      @resource = resource
      @mode = mode
    end

    def full? = @mode == :full
    def photos = @photos ||= PostPhotos.for(@resource)
    def tiles = full? ? photos : photos.first(STREAM_COUNT)
    def more = photos.size - tiles.size
    def anchor_id(photo) = PostPhotos.anchor(photo).delete_prefix("#")

    # Indexes of the tiles to favour with a big one.
    def large
      return [0] unless full?

      marked = photos.each_index.select { photos[_1][:large] }
      marked.empty? ? Mosaic.default_large(photos.size) : marked
    end

    # The last stream tile stands for the hidden photos: it links to the first
    # of them. Every other tile links to its own photo.
    def last_with_more?(i) = i == tiles.size - 1 && more.positive?
    def href(i) = "#{url}#{PostPhotos.anchor(last_with_more?(i) ? photos[STREAM_COUNT] : tiles[i])}"
    def label(i) = last_with_more?(i) ? "#{tiles[i][:alt]} (and #{more} more)" : nil

    def info(photo) = PhotoProcessor.lookup!(Bridgetown::Current.site.data.photos, photo[:image])
    def largest_jpeg(photo) = info(photo).then { PhotoProcessor.jpeg_path(_1, max: _1[:widths].max) }

    def ratios = @ratios ||= tiles.map { |photo| info(photo).then { _1[:width].fdiv(_1[:height]) } }
    def wide = @wide ||= Mosaic.arrange(ratios, cols: Mosaic::WIDE, large:)
    def slim = @slim ||= Mosaic.arrange(ratios, cols: Mosaic::SLIM, large:)

    def mosaic_style = "--wide-rows:#{wide.height};--slim-rows:#{slim.height}"

    def tile_style(i)
      style = "--wide:#{grid_area(wide.tiles[i])};--slim:#{grid_area(slim.tiles[i])}"
      tiles[i][:focus] ? "#{style};--focus:#{tiles[i][:focus]}" : style
    end

    def picture(i)
      sizes = Mosaic.sizes(ratios[i], wide: wide.tiles[i], slim: slim.tiles[i], width: full? ? PAGE_WIDTH : STREAM_WIDTH)
      Picture.new(image: tiles[i][:image], alt: tiles[i][:alt], eager: full? && i.zero?, sizes:)
    end

    def title = PostType.title(@resource)
    def url = PostUrl.for(@resource)

    private

    def grid_area(tile) = "#{tile.y + 1}/#{tile.x + 1}/span #{tile.h}/span #{tile.w}"
  end
end
