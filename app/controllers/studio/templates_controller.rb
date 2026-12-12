module Studio
  class TemplatesController < ApplicationController
    before_action :set_template, only: %i[ show edit update destroy ]

    # GET /studio/templates
    def index
      @templates = Template.order(:name)
    end

    # GET /studio/templates/1
    def show
    end

    # GET /studio/templates/new
    def new
      @template = Template.new
    end

    # GET /studio/templates/1/edit
    def edit
    end

    # POST /studio/templates
    def create
      @template = Template.new(template_params)

      if @template.save
        redirect_to [ :studio, @template ], notice: "Template was successfully created."
      else
        render :new, status: :unprocessable_content
      end
    end

    # PATCH/PUT /studio/templates/1
    def update
      if @template.update(template_params)
        redirect_back fallback_location: [ :studio, @template ], notice: "Template was successfully updated.", status: :see_other
      else
        render :edit, status: :unprocessable_content
      end
    end

    # DELETE /studio/templates/1
    def destroy
      @template.destroy!

      redirect_to studio_templates_path, notice: "Template was successfully destroyed.", status: :see_other
    end

    private
      def set_template
        @template = Template.find(params.expect(:id))
      end

      def template_params
        params.expect(template: [ :name, :layout, :active ])
      end
  end
end
