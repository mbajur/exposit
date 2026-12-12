class SectionItem < ApplicationRecord
  belongs_to :section
  belongs_to :item, polymorphic: true
  delegated_type :item, types: %w[Exhibit]

  # 1-based, gap-free ordering within a section. Changing section_id moves the item to
  # the other section's list (at `position`, or the end), closing the gap it left.
  positioned on: :section

  # Full public path from the sections tree and the item, e.g. "/work/painting/oil/my-exhibit"
  # (slugs of the section's ancestors, the section and the item). Kept up to date here when
  # the item changes section, by Section when a section's slug/parent changes, and by the
  # item when its slug changes.
  validate :item_slug_unique_in_section, if: -> { section_id_changed? && section && item }

  before_save :assign_materialized_path, if: -> { new_record? || section_id_changed? || materialized_path.blank? }

  # Public URL of the item's page (routed by SectionItemsController#show).
  def path
    materialized_path
  end

  def build_materialized_path
    "/" + [ *section.slug_path, item.slug ].join("/")
  end

  def refresh_materialized_path!
    update_column(:materialized_path, build_materialized_path)
  end

  # Lightweight link data for Liquid (navigation); the item's full data comes from the
  # item itself (e.g. Exhibit#to_liquid).
  def to_liquid
    {
      "id" => id,
      "position" => position,
      "type" => item_type.underscore,
      "title" => item.title,
      "slug" => item.slug,
      "path" => path,
      "item" => item.to_liquid
    }
  end

  private
    # Item slugs are unique per section (Exhibit#scope_for_slug_generator); moving an item
    # into a section that already has its slug is refused.
    def item_slug_unique_in_section
      siblings = SectionItem.where(section_id: section_id, item_type: item_type).where.not(id: id)
      if siblings.where(item_id: item.class.where(slug: item.slug).select(:id)).exists?
        errors.add(:base, "#{section.title} already has an item with the slug \"#{item.slug}\"")
      end
    end

    def assign_materialized_path
      self.materialized_path = build_materialized_path
    end
end
