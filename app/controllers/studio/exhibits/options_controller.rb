module Studio
  module Exhibits
    # Format options: values for the options ({% option_text %}, {% option_enum %},
    # {% option_bool %}) declared by
    # the exhibit's format in the active template, edited in the global modal:
    # /studio/exhibits/:exhibit_id/options/edit. Values are stored in exhibit.format_options
    # (name => value) and merged on save, so values of other formats' options are kept.
    class OptionsController < ApplicationController
      before_action :set_exhibit, :set_format

      def edit
        @values = @format&.option_values(@exhibit.format_options) || {}
      end

      # Only the format's declared options are accepted, and only valid values (enums: one of
      # theirs, bools: checkbox "1"/"0"); values are stored cast (bools as true/false).
      def update
        return head :unprocessable_content unless @format

        definitions = @format.option_definitions.index_by(&:name)
        submitted = params.fetch(:options, {}).permit(*definitions.keys).to_h
        invalid, valid = submitted.partition { |name, value| !definitions[name].valid?(value) }
        @errors = invalid.map { |name, _| definitions[name].invalid_message }
        values = valid.to_h { |name, value| [ name, definitions[name].cast(value) ] }

        if @errors.empty? && @exhibit.update(format_options: @exhibit.format_options.merge(values))
          respond_to do |format|
            format.turbo_stream { render turbo_stream: turbo_stream.action(:close_modal, MODAL_FRAME_ID) }
            format.html { redirect_to edit_studio_exhibit_path(@exhibit), notice: "Format options were saved.", status: :see_other }
          end
        else
          @errors += @exhibit.errors.full_messages
          @values = @format.option_values(@exhibit.format_options.merge(values))
          render :edit, status: :unprocessable_content
        end
      end

      private
        def set_exhibit
          @exhibit = Exhibit.find(params.expect(:exhibit_id))
        end

        # `format_key` (sent by the edit form, so the modal follows the format picked there even
        # before saving; blank = template default) overrides the exhibit's saved format.
        def set_format
          @template = ::Template.active
          @format_key = params.key?(:format_key) ? params[:format_key].presence : @exhibit.format_key
          @format = @template&.format_for(@format_key)
        end
    end
  end
end
