module Exposit::Admin
  class ItemMediaController < ApplicationController
    include NodeTreeLayout

    ITEM_TYPES = { exhibit_id: Exhibit, link_id: Link }.freeze

    before_action :set_item
    before_action :set_item_medium, only: %i[ move destroy ]

    def index
    end

    def create
      media = Current.site.media.new(params.expect(media: [ :file ]))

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

    def move
      @item_medium.update!(position: params.expect(:position))
      head :no_content
    rescue Positioning::Error => e
      render plain: e.message, status: :unprocessable_content
    end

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
        @item = model.where(site: Current.site).find(params[key])
      end

      def set_item_medium
        @item_medium = @item.item_media.includes(media: { file_attachment: :blob }).find_by!(media_id: params.expect(:id))
      end

      def item_path
        polymorphic_path([ @item, :media_index ])
      end
  end
end
