module Studio
  class ExhibitsController < ApplicationController
    before_action :set_exhibit, only: %i[ show edit update destroy ]

    # GET /studio/exhibits
    def index
      @exhibits = Exhibit.includes(:section).order(:created_at)
    end

    # GET /studio/exhibits/1
    def show
    end

    # GET /studio/exhibits/new
    def new
      @exhibit = Exhibit.new(section_id: params[:section_id])
    end

    # GET /studio/exhibits/1/edit
    def edit
    end

    # POST /studio/exhibits
    # Saving the exhibit also creates the SectionItem linking it to the selected section.
    def create
      @exhibit = Exhibit.new(create_exhibit_params)

      if @exhibit.save
        redirect_to [ :studio, @exhibit ], notice: "Exhibit was successfully created."
      else
        render :new, status: :unprocessable_content
      end
    end

    # PATCH/PUT /studio/exhibits/1
    def update
      if @exhibit.update(update_exhibit_params)
        redirect_to [ :studio, @exhibit ], notice: "Exhibit was successfully updated.", status: :see_other
      else
        render :edit, status: :unprocessable_content
      end
    end

    # DELETE /studio/exhibits/1
    def destroy
      @exhibit.destroy!

      redirect_to studio_exhibits_path, notice: "Exhibit was successfully destroyed.", status: :see_other
    end

    private
      def set_exhibit
        @exhibit = Exhibit.find(params.expect(:id))
      end

      def create_exhibit_params
        params.expect(exhibit: [ :title, :section_id, :format_key ])
      end

      # The section is only chosen on create; edits can't move an exhibit.
      def update_exhibit_params
        params.expect(exhibit: [ :title, :description, :format_key, :published ])
      end
  end
end
