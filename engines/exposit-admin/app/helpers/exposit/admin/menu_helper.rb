module Exposit::Admin::MenuHelper
  def admin_menu_link(label, path, active:)
    current = active.include?(controller_name) || active.any? { |name| controller_path.start_with?("exposit/admin/#{name}/") }
    link_to label, path, class: [ "lowercase no-underline transition-[color] ease-in focus:outline focus:outline-dotted focus:outline-current max-md:inline-block max-md:py-3", current ? "border-b border-black text-black max-md:border-0 max-md:underline max-md:underline-offset-3" : "text-muted" ].join(" "),
                         aria: { current: ("page" if current) }
  end

  def admin_tab_class(current)
    current ? "text-black" : "text-muted no-underline transition-[color] ease-in focus:outline focus:outline-dotted focus:outline-current hover:underline focus:underline"
  end

  # [ label, path, current ] of each section, for the list on the left and for the tabs on phones.
  def settings_sections
    # Not current_page?, which is false when a failed save is shown.
    [ [ "General", settings_general_path, "general" ] ].map { |label, path, controller| [ label, path, controller_name == controller ] }
  end

  def home_resource?(record)
    Current.site.home_resource_type == record.class.polymorphic_name && Current.site.home_resource_id == record.id
  end

  def hidden_resource?(record)
    record.hide_from_index
  end

  def home_badge(record)
    tag.span("Home", class: "border rounded-full px-1 text-sm lowercase text-active") if home_resource?(record)
  end

  def hidden_badge(record)
    tag.span("Hidden", class: "border rounded-full px-1 text-sm lowercase text-danger") if hidden_resource?(record)
  end

  def draft_badge(record)
    tag.span("Draft", class: "border rounded-full px-1 text-sm lowercase text-muted") if !record.published?
  end
end
