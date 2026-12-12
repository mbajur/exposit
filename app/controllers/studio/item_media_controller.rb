module Studio
  # Media attached to an item (any model including HasMedia), managed inline on the item's
  # edit page: upload, reorder and remove, e.g. /studio/exhibits/:exhibit_id/media.
  # `:id` is the Media id.
  class ItemMediaController < ApplicationController
    # Route param => model for every item type mounted with the :media_attachable concern.
    ITEM_TYPES = { exhibit_id: Exhibit }.freeze

    before_action :set_item
    before_action :set_item_medium, only: %i[ move destroy ]

    # Uploads a new Media and appends it to the item.
    def create
      media = Media.new(params.expect(media: [ :file ]))

      if media.valid?
        Media.transaction do
          media.save!
          @item.item_media.create!(media: media)
        end
        redirect_to item_path, notice: "Media was successfully added.", status: :see_other
      else
        redirect_to item_path, alert: media.errors.full_messages.to_sentence, status: :see_other
      end
    end

    # Drag & drop reordering (sortable Stimulus controller). `position` is anything the
    # positioning gem accepts, typically JSON like {"after": <item_medium_id>} or {"after": null}
    # for the first slot.
    def move
      @item_medium.update!(position: params.expect(:position))
      head :no_content
    rescue Positioning::Error => e
      render plain: e.message, status: :unprocessable_content
    end

    # Removes the media from the item, deleting the file once nothing else uses it.
    def destroy
      media = @item_medium.media
      Media.transaction do
        @item_medium.destroy!
        media.destroy! unless media.item_media.exists?
      end

      redirect_to item_path, notice: "Media was successfully removed.", status: :see_other
    end

    private
      def set_item
        key, model = ITEM_TYPES.find { |key, _| params.key?(key) }
        @item = model.find(params[key])
      end

      def set_item_medium
        @item_medium = @item.item_media.includes(:media).find_by!(media_id: params.expect(:id))
      end

      # Where media is managed: the item's edit page.
      def item_path
        edit_polymorphic_path([ :studio, @item ])
      end
  end
end
