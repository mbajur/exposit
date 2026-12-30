class Site::Drop < Liquid::Drop
  def initialize(site)
    @site = site
  end

  def title  = @site.title
  # Templates build absolute addresses with it.
  def domain = @site.canonical_host

  # Read from the database only when a template asks for it.
  def favicon_url = @site.favicon_url

  def liquid_method_missing(name)
    custom[name]
  end

  def to_h
    custom.merge("title" => title, "domain" => domain, "favicon_url" => favicon_url)
  end

  def as_json(*)
    to_h
  end

  private
    def custom
      @site.custom.to_h.stringify_keys
    end
end
