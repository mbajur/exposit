module Exposit::Admin::SortableHelper
  def sortable_list_tag(tag_name = :ul, group: nil, params: nil, axis: nil, touch: nil, **options, &block)
    data = { controller: "sortable" }
    data[:sortable_group_value] = group if group
    data[:sortable_params_value] = params.to_json if params
    data[:sortable_axis_value] = axis if axis
    data[:sortable_touch_value] = touch if touch

    content_tag(tag_name, **sortable_merge(options, class: "sortable", data: data), &block)
  end

  def sortable_item_tag(record, url:, tag_name: :li, **options, &block)
    data = { sortable_target: "item", sortable_id: record.id, sortable_url: url }

    content_tag(tag_name, **sortable_merge(options, id: dom_id(record), class: "sortable__item", data: data), &block)
  end

  def sortable_handle_tag(label = "[m]", **options, &block)
    label = capture(&block) if block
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
