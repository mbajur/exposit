class Template < Exposit::Record
  DEFAULT_FORMAT = "default".freeze

  LIQUID = Liquid::Environment.build do |env|
    env.register_filter(Template::MediaFilters)
    env.register_filter(Template::DebugFilters)
    env.register_filter(Template::PaginationFilters)
    env.register_tag("paginate", Template::PaginateTag)
    env.register_tag("format", Template::FormatTag)
    env.register_tag("option_text", Template::OptionTextTag)
    env.register_tag("option_rich_text", Template::OptionRichTextTag)
    env.register_tag("option_enum", Template::OptionEnumTag)
    env.register_tag("option_bool", Template::OptionBoolTag)
  end

  belongs_to :site, default: -> { Current.site }

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true, uniqueness: { scope: :site_id }
  validates :layout, liquid: { environment: LIQUID }
  validate :formats_well_formed

  before_save :deactivate_others, if: -> { active? && will_save_change_to_active? }

  def self.active
    find_by(active: true)
  end

  def liquid
    @liquid = nil if @liquid_source != layout
    @liquid_source = layout
    @liquid ||= Liquid::Template.parse(layout.to_s, environment: LIQUID, error_mode: :strict)
  end

  def formats
    liquid.root.nodelist.grep(Template::FormatTag).index_by(&:key)
  rescue Liquid::SyntaxError
    {}
  end

  def format_keys
    formats.keys
  end

  def format_for(key)
    formats[key.presence] || formats[DEFAULT_FORMAT]
  end

  # page and url are for the paginate tag: the requested page number, and the address without it.
  def render(assigns = {}, format: nil, options: {}, page: nil, url: nil)
    registers = { page:, url: }
    assigns = assigns.deep_stringify_keys
    content = if (definition = format_for(format))
      context = Liquid::Context.build(environment: LIQUID, environments: [ assigns.merge("options" => definition.options_to_liquid(options)) ], registers: registers)
      definition.render_body(context)
    end
    liquid.render(assigns.merge("content" => content.to_s), registers: registers)
  end

  def render_layout(assigns = {}, page: nil, url: nil)
    liquid.render(assigns.deep_stringify_keys.merge("content" => ""), registers: { page:, url: })
  end

  private
    def deactivate_others
      Template.where(site_id: site_id, active: true).where.not(id: id).update_all(active: false, updated_at: Time.current)
    end

    # Option tags nested anywhere but directly in a format would be silently ignored.
    def formats_well_formed
      definitions = liquid.root.nodelist.grep(Template::FormatTag)

      definitions.map(&:key).tally.select { |_, count| count > 1 }.each_key do |key|
        errors.add(:layout, :duplicate_format, message: %(defines format "#{key}" more than once))
      end

      placed = definitions.sum { |format| format.nodelist.grep(Template::OptionTag).size }
      if liquid_nodes(liquid.root).grep(Template::OptionTag).size > placed
        errors.add(:layout, :misplaced_option, message: "has option tags outside a format block; put them directly inside {% format %}")
      end

      definitions.each do |format|
        format.option_definitions.map(&:name).tally.select { |_, count| count > 1 }.each_key do |name|
          errors.add(:layout, :duplicate_option, message: %(declares option "#{name}" more than once in format "#{format.key}"))
        end
      end
    rescue Liquid::SyntaxError
      # reported by the liquid validator
    end

    def liquid_nodes(node)
      children = node.respond_to?(:nodelist) ? Array(node.nodelist) : []
      children.flat_map { |child| [ child, *liquid_nodes(child) ] }
    end
end
