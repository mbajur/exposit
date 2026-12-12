# Public pages: section items (by materialized path) and the home page. The item's format (a {% format %} block of the active
# Template) is rendered into the layout's `{{ content }}`, like `yield` in Rails layouts.
class SectionItemsController < ApplicationController
  skip_before_action :authenticate_user! # the public site…
  before_action :require_access_to_private_site # …unless it's private (Setting#private_site)
  # Associations used by Exhibit#to_liquid, preloaded for every item in `sections`.
  ITEM_PRELOADS = [ :rich_text_description, :section, { media: [] } ].freeze

  # GET /: the home page set in Settings (Homeable). An exhibit renders like its own page;
  # a section renders the layout with `section` set and no `page`/`content`.
  def home
    case (resource = Setting.instance.home_resource)
    when Exhibit then render_item(resource.section_item || raise(ActiveRecord::RecordNotFound))
    when Section then render_template { |template| template.render_layout(liquid_assigns(resource)) }
    else raise ActiveRecord::RecordNotFound, "No home page set"
    end
  end

  # GET /*materialized_path, e.g. /work/painting/sunset
  def show
    render_item SectionItem.includes(:section, :item).find_by!(materialized_path: "/#{params.expect(:materialized_path)}")
  end

  private
    def setting
      @setting ||= Setting.instance
    end

    # A private site answers visitors who aren't signed in with 503 (no redirect to sign in,
    # so it doesn't reveal the Studio).
    def require_access_to_private_site
      return unless setting.private_site? && !user_signed_in?

      response.headers["Retry-After"] = "3600"
      render file: Rails.public_path.join("503.html"), layout: false, status: :service_unavailable
    end

    def render_item(section_item)
      item = section_item.item
      render_template do |template|
        template.render(liquid_assigns(section_item.section, item), format: item.format_key, options: item.format_options)
      end
    end

    def render_template
      if (template = Template.active)
        render html: yield(template).html_safe
      else
        render plain: "No active template.", status: :service_unavailable
      end
    end

    # Variables available in the template layout. Values are output unescaped, so
    # templates should use `| escape` for plain-text fields where needed.
    def liquid_assigns(section, item = nil)
      sections = Section.published.order(:position).includes(:rich_text_description, items: { item: ITEM_PRELOADS }).map(&:to_liquid)

      {
        settings: setting.to_liquid,
        section: sections.find { |s| s["id"] == section.id } || section.to_liquid, # reuse the preloaded data
        page: item&.to_liquid,
        sections: sections
      }
    end
end
