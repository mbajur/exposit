module Exposit::Admin::MenuHelper
  def admin_menu_link(label, path, active:)
    current = active.include?(controller_name) || active.any? { |name| controller_path.start_with?("exposit/admin/#{name}/") }
    link_to label, path, class: [ "ttl link", current ? "bb b--black black" : "gray" ].join(" "),
                         aria: { current: ("page" if current) }
  end

  def home_resource?(record)
    @home_setting ||= Setting.instance
    @home_setting.home_resource_type == record.class.polymorphic_name && @home_setting.home_resource_id == record.id
  end

  def hidden_resource?(record)
    record.hide_from_index
  end

  def home_badge(record)
    tag.span("Home", class: "ba br-pill ph1 f6 ttl  dark-green") if home_resource?(record)
  end

  def hidden_badge(record)
    tag.span("Hidden", class: "ba br-pill ph1 f6 ttl  dark-red") if hidden_resource?(record)
  end

  def draft_badge(record)
    tag.span("Draft", class: "ba br-pill ph1 f6 ttl gray") if !record.published?
  end

  def settings_menu_link(label, path)
    current = current_page?(path)
    link_to label, path, class: [ "link", current ? "b black" : "blue dim" ].join(" "),
                         aria: { current: ("page" if current) }
  end
end
