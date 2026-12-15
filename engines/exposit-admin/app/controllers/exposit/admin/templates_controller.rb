module Exposit::Admin
  class TemplatesController < ApplicationController
    before_action :set_template, only: %i[ show edit update destroy ]

    def index
      @templates = Current.site.templates.order(:name)
    end

    def show
    end

    def new
      @template = Current.site.templates.new
    end

    def edit
    end

    def create
      @template = Current.site.templates.new(template_params)

      if @template.save
        redirect_to @template, notice: "Template was successfully created."
      else
        render :new, status: :unprocessable_content
      end
    end

    def update
      saved = @template.update(template_params)

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update("template_errors", partial: "errors", locals: { template: @template }),
                 status: saved ? :ok : :unprocessable_content
        end
        format.html do
          if saved
            redirect_back fallback_location: @template, notice: "Template was successfully updated.", status: :see_other
          else
            render :edit, status: :unprocessable_content
          end
        end
      end
    end

    def destroy
      @template.destroy!

      redirect_to templates_path, notice: "Template was successfully destroyed.", status: :see_other
    end

    private
      def set_template
        @template = Current.site.templates.find(params.expect(:id))
      end

      def template_params
        params.expect(template: [ :name, :layout, :active ])
      end
  end
end
