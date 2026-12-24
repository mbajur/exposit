module Exposit::Admin::MenuHelper
  def admin_menu_link(label, path, active:)
    current = active.include?(controller_name) || active.any? { |name| controller_path.start_with?("exposit/admin/#{name}/") }
    link_to label, path, class: [ "lowercase no-underline transition-[color] ease-in focus:outline focus:outline-dotted focus:outline-current", current ? "border-b border-black text-black" : "text-muted" ].join(" "),
                         aria: { current: ("page" if current) }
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
