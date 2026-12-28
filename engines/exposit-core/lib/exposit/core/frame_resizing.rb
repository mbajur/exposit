module Exposit
  module Core
    # Added to ImageProcessing::Vips::Processor, so variants can use it like any other operation.
    module FrameResizing
      # resize_to_fill for animations. Before libvips 8.19 that one crops the frames, which are
      # stacked in one tall image, as if they were a single picture, leaving a still.
      def resize_frames_to_fill(width, height)
        frame_height = frame_height_of(image)
        count = image.height / frame_height

        resized = if image.width * height > width * frame_height
          thumbnail(::Vips::MAX_COORD, height)
        else
          thumbnail(width, ::Vips::MAX_COORD)
        end
        frame_height = resized.height / count
        width, height = [ width, resized.width ].min, [ height, frame_height ].min
        left, top = (resized.width - width) / 2, (frame_height - height) / 2
        return resized.crop(left, top, width, height) if count == 1

        frames = Array.new(count) { |index| resized.crop(left, top + index * frame_height, width, height) }
        ::Vips::Image.arrayjoin(frames, across: 1).mutate { _1.set_type!(GObject::GINT_TYPE, "page-height", height) }
      end

      private
        def frame_height_of(image)
          image.get_fields.include?("page-height") ? image.get("page-height") : image.height
        end
    end
  end
end
