module Exposit::Admin::BlocksHelper
  def block_label(block)
    case block.blockable
    when Media then block.media.title.presence || block.media.original_filename
    else block.blockable_type
    end
  end
end
