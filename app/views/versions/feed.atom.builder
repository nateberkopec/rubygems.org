# frozen_string_literal: true

xml.instruct!

xml.feed "xmlns" => "http://www.w3.org/2005/Atom" do
  xml.title   page.title
  xml.link    "rel" => "self",      "href" => rubygems_url(format: :atom)
  xml.link    "rel" => "alternate", "href" => rubygems_url
  xml.id      rubygems_url

  xml.updated(page.entries.first.gem_updated_at.iso8601) if page.entries.any?

  xml.author { xml.name "Rubygems" }

  page.entries.each do |version|
    xml.entry do
      xml.title     version.title
      xml.link      "rel" => "alternate", "href" => rubygem_version_url(version.gem_slug, version.slug)
      xml.id        rubygem_version_url(version.gem_slug, version.slug)
      xml.updated   version.created_at.iso8601
      xml.author    { |author| author.name h(version.authors) }
      xml.summary   version.summary if version.summary
      xml.content   "type" => "html" do
        xml.text! h(version.description)
      end
    end
  end
end
