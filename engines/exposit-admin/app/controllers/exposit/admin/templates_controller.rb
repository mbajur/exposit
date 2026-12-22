module Exposit::Admin
  class TemplatesController < ApplicationController
    helper_method :templates

    before_action :set_template, only: %i[ show edit update activate destroy ]

    def index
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
        redirect_to edit_template_path(@template), notice: "Template was successfully created."
      else
        render :new, status: :unprocessable_content
      end
    end

    def update
      saved = @template.update(template_params)

      respond_to do |format|
        format.turbo_stream do
          streams = [ turbo_stream.update("template_errors", partial: "errors", locals: { template: @template }) ]
          streams << turbo_stream.update("template_formats", partial: "formats", locals: { template: @template }) if saved
          render turbo_stream: streams, status: saved ? :ok : :unprocessable_content
        end
        format.html do
          if saved
            redirect_to edit_template_path(@template), notice: "Template was successfully updated.", status: :see_other
          else
            render :edit, status: :unprocessable_content
          end
        end
      end
    end

    def activate
      if @template.update(active: true)
        redirect_to @template, notice: %("#{@template.name}" is now the active template.), status: :see_other
      else
        redirect_to @template, alert: %("#{@template.name}" can't be activated: #{@template.errors.full_messages.to_sentence}.), status: :see_other
      end
    end

    def destroy
      @template.destroy!

      redirect_to templates_path, notice: "Template was successfully destroyed.", status: :see_other
    end

    private
      def page_layout
        action_name.in?(%w[ index show ]) ? "exposit/admin/templates" : super
      end

      def templates
        @templates ||= Current.site.templates.order(:name).load
      end

      def set_template
        @template = Current.site.templates.find(params.expect(:id))
      end

      def template_params
        params.expect(template: [ :name, :layout, :active ])
      end
  end
end
