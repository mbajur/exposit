module Exposit::Admin::BlocksHelper
  def block_label(block)
    case block.blockable
    when Media then block.media.title.presence || block.media.original_filename
    when Text then block.text.body.to_plain_text.truncate(40).presence || "Text"
    else block.blockable_type
    end
  end
end
