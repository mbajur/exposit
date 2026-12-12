# Markup for drag & drop lists driven by sortable_controller.js.
module SortableHelper
  # group:  lists with the same group can exchange items (omit to only sort within the list)
  # params: extra params sent when an item is dropped into this list, e.g. { section_id: 1 }
  # axis:   :y (default) for vertical lists, :x for rows and wrapping grids
  def sortable_list_tag(tag_name = :ol, group: nil, params: nil, axis: nil, **options, &block)
    data = { controller: "sortable" }
    data[:sortable_group_value] = group if group
    data[:sortable_params_value] = params.to_json if params
    data[:sortable_axis_value] = axis if axis

    content_tag(tag_name, **sortable_merge(options, class: "sortable", data: data), &block)
  end

  # record: model whose id is used as the relative position reference
  # url:    PATCH endpoint receiving `position` (+ the list's params)
  def sortable_item_tag(record, url:, tag_name: :li, **options, &block)
    data = { sortable_target: "item", sortable_id: record.id, sortable_url: url }

    content_tag(tag_name, **sortable_merge(options, id: dom_id(record), class: "sortable__item", data: data), &block)
  end

  # Drag handle; must be inside a sortable_item_tag. Items can only be dragged by it.
  def sortable_handle_tag(label = "[m]", **options)
    content_tag(:span, label, **sortable_merge(options, class: "sortable__handle", title: "Drag to reorder", data: { sortable_handle: true }))
  end

  private
    def sortable_merge(options, defaults)
      options = options.dup
      classes = [ defaults.delete(:class), options.delete(:class) ].compact.join(" ")
      data = defaults.delete(:data).merge(options.delete(:data) || {})

      defaults.merge(options).merge(class: classes, data: data)
    end
end
