# Site layout as a Liquid template. Only one template can be active at a time.
#
# A template also defines the exhibit formats, as top-level blocks in its layout:
#
#   {% format "gallery" %}<h1>{{ page.title }}</h1>…{% endformat %}
#
# An exhibit picks a format by key; its rendered body is the layout's `{{ content }}`.
# Formats can declare options ({% option_text %}, {% option_enum %}, {% option_bool %}; see Template::OptionTag),
# available in the format as `{{ options.<name> }}`.
class Template < ApplicationRecord
  # Format used for exhibits without one, or whose format this template doesn't define.
  DEFAULT_FORMAT = "default".freeze

  # Liquid environment for templates: the standard tags plus `format` and its options.
  LIQUID = Liquid::Environment.build do |env|
    env.register_tag("format", Template::FormatTag)
    env.register_tag("option_text", Template::OptionTextTag)
    env.register_tag("option_enum", Template::OptionEnumTag)
    env.register_tag("option_bool", Template::OptionBoolTag)
  end

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true, uniqueness: true
  validates :layout, liquid: { environment: LIQUID }
  validate :formats_well_formed

  # Marking a template active unmarks the previously active one (same transaction).
  before_save :deactivate_others, if: -> { active? && will_save_change_to_active? }

  def self.active
    find_by(active: true)
  end

  # Parsed layout (memoized until the layout changes). Raises Liquid::SyntaxError when invalid.
  def liquid
    @liquid = nil if @liquid_source != layout
    @liquid_source = layout
    @liquid ||= Liquid::Template.parse(layout.to_s, environment: LIQUID, error_mode: :strict)
  end

  # Format definitions by key, in the order they appear. Empty when the layout is invalid.
  def formats
    liquid.root.nodelist.grep(Template::FormatTag).index_by(&:key)
  rescue Liquid::SyntaxError
    {}
  end

  def format_keys
    formats.keys
  end

  # The format to use for `key`, falling back to the "default" format; nil if neither exists.
  def format_for(key)
    formats[key.presence] || formats[DEFAULT_FORMAT]
  end

  # Renders the layout with the given variables; `content` is the given format rendered with
  # the same variables plus `options` (the given option values, resolved against the format's
  # definitions). Content is empty when there's no such format and no default. Never raises
  # at render time: runtime errors are output inline as "Liquid error: ...", and unknown
  # filters/variables are ignored.
  def render(assigns = {}, format: nil, options: {})
    assigns = assigns.deep_stringify_keys
    content = if (definition = format_for(format))
      context = Liquid::Context.build(environment: LIQUID, environments: [ assigns.merge("options" => definition.option_values(options)) ])
      definition.render_body(context)
    end
    liquid.render(assigns.merge("content" => content.to_s))
  end

  # Renders the layout alone, with empty `content` (pages that aren't items, e.g. a section
  # set as the home page).
  def render_layout(assigns = {})
    liquid.render(assigns.deep_stringify_keys.merge("content" => ""))
  end

  private
    def deactivate_others
      Template.where(active: true).where.not(id: id).update_all(active: false, updated_at: Time.current)
    end

    # Unique format keys; option tags only directly inside a format (not in the layout, nor
    # nested in another tag, where they'd be silently ignored); unique option names per format.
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

    # Every node in the parse tree under `node` (tags, blocks and their bodies).
    def liquid_nodes(node)
      children = node.respond_to?(:nodelist) ? Array(node.nodelist) : []
      children.flat_map { |child| [ child, *liquid_nodes(child) ] }
    end
end
