module Exposit::Admin::NodesHelper
  def node_parent_options(node)
    excluded = node.persisted? ? node.self_and_descendants.ids : []

    Current.site.nodes.tree.filter_map do |candidate, depth|
      next if excluded.include?(candidate.id)

      [ "#{"— " * depth}#{candidate.title}", candidate.id ]
    end
  end

  def node_mount_options(node)
    [ [ node.slug_path, "slug" ], [ "/", "root" ] ]
  end

  def node_website_path(node)
    node.path == "/" ? exposit_front.root_path : exposit_front.node_path(node.path.delete_prefix("/"))
  end

  # The entries of a node's menu and their labels. Goes by the node's type only, as the menu's placeholder is
  # made before the node is known.
  def node_menu_entries(node)
    { edit: "Edit", add_child: ("Add child" if node.can_have_children?), preview: "Preview ↗", up: "Move up", down: "Move down" }.compact
  end

  def node_type_options
    Node::TYPES.map { |type| [ type.constantize.model_name.human, type ] }
  end

  def node_format_options(node, template = Current.site.templates.active)
    keys = template&.format_keys || []
    options = keys.map { |key| [ key, key ] }
    if node.format_key && keys.exclude?(node.format_key)
      # Keep an unknown key selectable so saving the form doesn't drop it.
      options << [ "#{node.format_key} (not in the active template)", node.format_key ]
    end
    options_for_select(options, node.format_key)
  end

  def node_format_hint(node, template = Current.site.templates.active)
    if template.nil?
      "There's no active template; formats are defined in the active template."
    elsif node.format_key && template.format_keys.exclude?(node.format_key)
      %(The active template "#{template.name}" doesn't define this format, so its "#{::Template::DEFAULT_FORMAT}" format is used.)
    elsif template.format_keys.empty?
      %(The active template "#{template.name}" doesn't define any formats yet.)
    end
  end

  def folded_node_ids
    @folded_node_ids ||= cookies[:admin_tree_folded].to_s.split(",").filter_map { Integer(_1, exception: false) }.to_set
  end

  def custom_data_fields_partial(node)
    prefix = "exposit/admin/#{node.model_name.route_key}"
    "#{prefix}/custom_data_fields" if lookup_context.exists?("custom_data_fields", [ prefix ], true)
  end
end
