module Studio
  class SectionsController < ApplicationController
    before_action :set_section, only: %i[ show edit update move destroy ]

    # GET /sections or /sections.json
    def index
      # Grouped by parent for rendering the tree (studio/sections/_tree).
      @sections_by_parent = Section.order(:position).with_rich_text_description.includes(items: :item).group_by(&:parent_id)
    end

    # GET /sections/1 or /sections/1.json
    def show
    end

    # GET /sections/new
    def new
      # ?parent_id= preselects the parent ("New sub-section" link).
      @section = Section.new(parent_id: params[:parent_id])
    end

    # GET /sections/1/edit
    def edit
    end

    # POST /sections or /sections.json
    def create
      @section = Section.new(section_params)

      respond_to do |format|
        if @section.save
          format.html { redirect_to [ :studio, @section ], notice: "Section was successfully created." }
          format.json { render :show, status: :created, location: [ :studio, @section ] }
        else
          format.html { render :new, status: :unprocessable_content }
          format.json { render json: @section.errors, status: :unprocessable_content }
        end
      end
    end

    # PATCH/PUT /sections/1 or /sections/1.json
    def update
      respond_to do |format|
        if @section.update(section_params)
          format.html { redirect_to [ :studio, @section ], notice: "Section was successfully updated.", status: :see_other }
          format.json { render :show, status: :ok, location: [ :studio, @section ] }
        else
          format.html { render :edit, status: :unprocessable_content }
          format.json { render json: @section.errors, status: :unprocessable_content }
        end
      end
    end

    # PATCH /studio/sections/1/move (drag & drop, see sortable_controller.js)
    def move
      @section.update!(position: params.expect(:position))
      head :no_content
    rescue Positioning::Error => e
      render plain: e.message, status: :unprocessable_content
    end

    # DELETE /sections/1 or /sections/1.json
    def destroy
      respond_to do |format|
        if @section.destroy
          format.html { redirect_to studio_sections_path, notice: "Section was successfully destroyed.", status: :see_other }
          format.json { head :no_content }
        else
          # Sections with sub-sections can't be destroyed (restrict_with_error).
          format.html { redirect_to [ :studio, @section ], alert: "This section has sub-sections. Move or destroy them first.", status: :see_other }
          format.json { render json: @section.errors, status: :unprocessable_content }
        end
      end
    end

    private
      # Use callbacks to share common setup or constraints between actions.
      def set_section
        @section = Section.find(params.expect(:id))
      end

      # Only allow a list of trusted parameters through.
      def section_params
        params.expect(section: [ :title, :description, :parent_id, :published, :position ])
      end
  end
end
