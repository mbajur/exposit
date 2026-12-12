module StudioHelper
  # Top menu link, highlighted when the current controller is one of `active`, or lives in a
  # namespace listed there (e.g. "settings" for studio/settings/*).
  def studio_menu_link(label, path, active:)
    current = active.include?(controller_name) || active.any? { |name| controller_path.start_with?("studio/#{name}/") }
    link_to label, path, class: [ "mr3 link", current ? "b black" : "blue dim" ].join(" "),
                         aria: { current: ("page" if current) }
  end

  # Whether `record` is the site's home page (Setting#home_resource). The settings row is
  # loaded once per request, so this is cheap in lists.
  def home_resource?(record)
    @home_setting ||= Setting.instance
    @home_setting.home_resource_type == record.class.polymorphic_name && @home_setting.home_resource_id == record.id
  end

  def hidden_resource?(record)
    record.hide_from_index
  end

  # "Home" label shown next to the home record's name.
  def home_badge(record)
    tag.span("Home", class: "ba br-pill ph1 f6 ttl bg-washed-green dark-green") if home_resource?(record)
  end

  def hidden_badge(record)
    tag.span("Hidden", class: "ba br-pill ph1 f6 ttl bg-washed-red dark-red") if hidden_resource?(record)
  end

  # Settings sub nav link, highlighted on its own page.
  def settings_menu_link(label, path)
    current = current_page?(path)
    link_to label, path, class: [ "link", current ? "b black" : "blue dim" ].join(" "),
                         aria: { current: ("page" if current) }
  end
end
