module Studio
  # Drag & drop of section items within and between sections (sections index).
  class SectionItemsController < ApplicationController
    # PATCH /studio/section_items/1/move
    # params: position - positioning gem value, e.g. {"after": <section_item_id>} / {"after": null}
    #         section_id - (optional) section to move the item into
    def move
      section_item = SectionItem.find(params.expect(:id))
      section_item.section = Section.find(params[:section_id]) if params[:section_id].present?
      section_item.position = params.expect(:position)
      section_item.save!

      head :no_content
    rescue Positioning::Error => e
      render plain: e.message, status: :unprocessable_content
    rescue ActiveRecord::RecordInvalid => e # e.g. the target section already has the item's slug
      render plain: e.record.errors.full_messages.to_sentence, status: :unprocessable_content
    end
  end
end
