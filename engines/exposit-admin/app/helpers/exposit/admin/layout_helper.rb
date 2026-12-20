# <% page_frame top_bar: false %>
# <% page_frame full_width: true %>
# <% page_frame do %>custom top bar…<% end %>
module Exposit::Admin::LayoutHelper
  def page_frame(top_bar: true, full_width: false, &block)
    @page_frame = { top_bar: block ? capture(&block) : top_bar, full_width: full_width }
    nil
  end

  # true (the admin menu), false (none) or the view's own markup.
  def page_frame_top_bar
    @page_frame ? @page_frame[:top_bar] : true
  end

  def page_frame_full_width?
    @page_frame ? @page_frame[:full_width] : false
  end
end
