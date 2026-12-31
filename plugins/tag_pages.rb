# The /tags/:term/ pages. The src/tags/tag.erb prototype makes one for every
# tag; prune! drops those without a usable slug ("!!!"), and records the rest in
# site.data.tag_pages as { term => url } for PostMeta and the sitemap.
module TagPages
  # The prototype generator downcases and strips terms.
  def self.term(tag) = tag.to_s.downcase.strip
  def self.slug(site, tag) = Bridgetown::Utils.slugify(term(tag), mode: site.config.slugify_mode)

  def self.tag_page?(page) = page.data["prototype"].is_a?(Hash) && page.data.key?("tag")

  # Drops unusable tag pages from site.generated_pages and returns the map.
  def self.prune!(site)
    site.generated_pages.reject! { tag_page?(_1) && slug(site, _1.data["tag"]).empty? }
    kept = site.generated_pages.select { tag_page?(_1) }
    kept.group_by(&:relative_url).each do |url, pages|
      next if pages.size < 2

      Bridgetown.logger.warn "TagPages:", "#{url} is shared by tags #{pages.map { _1.data["tag"] }.join(", ")}"
    end
    site.data.tag_pages = kept.to_h { [term(_1.data["tag"]), _1.relative_url] }
  end
end
