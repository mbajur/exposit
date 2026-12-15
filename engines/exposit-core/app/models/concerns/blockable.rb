# Content that lives in a Block. Destroyed with it.
module Blockable
  extend ActiveSupport::Concern

  included do
    has_one :block, as: :blockable, touch: true, dependent: :destroy
  end
end
