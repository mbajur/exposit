class Exhibit < ApplicationRecord
  # Slug from the title, unique within the exhibit's section (see #slug_scope); look
  # exhibits up by id, or by slug within a section.
  include Sluggable
  include HasMedia
  include Homeable

  has_one :section_item, as: :item, dependent: :destroy, autosave: true, validate: false
  has_one :section, through: :section_item

  # The slug is part of SectionItem#materialized_path.
  after_save -> { section_item.refresh_materialized_path! }, if: -> { saved_change_to_slug? && section_item&.persisted? }

  has_rich_text :description

  # Key of the {% format %} block in the active Template used to render the exhibit; blank
  # means the template's "default" format (see Template#format_for).
  normalizes :format_key, with: ->(key) { key.strip.presence }

  # `format_options` (json): values of format options by name ({% option_text %},
  # {% option_enum %}), for whichever format declares them, so switching formats keeps them.
  # Resolved against the format's definitions when rendering (Template#render).

  validates :title, presence: true
  validate :section_must_exist, on: :create

  def section_id
    section_item&.section_id
  end

  def section_id=(id)
    (section_item || build_section_item).section_id = id
  end

  # Everything templates need about the exhibit, as a string-keyed hash for Liquid
  # (`{{ item.title }}`, `{% for m in item.media %}`). Never exposes the password.
  def to_liquid
    {
      "id" => id,
      "type" => "exhibit",
      "title" => title,
      "slug" => slug,
      "path" => section_item&.path,
      "published" => published?,
      "hide_from_index" => hide_from_index?,
      "main" => main?,
      "password_protected" => password.present?,
      "description" => description.to_s,
      "description_text" => description.to_plain_text,
      "format" => format_key,
      "section" => section && { "id" => section.id, "title" => section.title, "slug" => section.slug, "path" => section.path },
      "media" => media.map(&:to_liquid),
      "created_at" => created_at&.iso8601,
      "updated_at" => updated_at&.iso8601
    }
  end

  private
    # Sluggable: exhibits in the same section.
    def slug_scope
      Exhibit.where(id: SectionItem.where(item_type: "Exhibit", section_id: section_id).select(:item_id))
    end

    def section_must_exist
      if section_id.blank?
        errors.add(:section_id, :blank)
      elsif !Section.exists?(section_id)
        errors.add(:section_id, :invalid)
      end
    end
end
