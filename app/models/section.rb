class Section < ApplicationRecord
  # Slug from the title, unique among all sections (duplicates become "work-2").
  include Sluggable

  has_many :items, -> { order(:position) }, class_name: "SectionItem", inverse_of: :section, dependent: :destroy

  # Sub-sections via parent_id (lft/rgt maintained by awesome_nested_set). Siblings are
  # ordered by `position`; a section with sub-sections can't be destroyed.
  acts_as_nested_set order_column: :position, dependent: :restrict_with_error
  has_rich_text :description

  include Homeable

  validates :title, presence: true
  validate :parent_is_not_self_or_descendant

  # Items' materialized paths include the slugs of their section and its ancestors. The
  # change is noted before saving because awesome_nested_set reloads the record after a
  # move (clearing saved_changes); defined after acts_as_nested_set, so it runs after the
  # tree (lft/rgt) has been updated.
  before_save -> { @refresh_materialized_paths = slug_changed? || parent_id_changed? }
  after_save :refresh_materialized_paths, if: -> { @refresh_materialized_paths }

  scope :published, -> { where(published: true) }

  # Global, 1-based, gap-free ordering of sections.
  positioned

  # [section, depth] pairs in tree order (depth-first, siblings by position) built from
  # one query; sections whose parent isn't in `sections` are skipped.
  def self.tree(sections = order(:position))
    by_parent = sections.group_by(&:parent_id)
    walk = ->(parent_id, depth) do
      by_parent.fetch(parent_id, []).flat_map { |section| [ [ section, depth ], *walk.(section.id, depth + 1) ] }
    end
    walk.(nil, 0)
  end

  # Public path of the section: /:section_slug (no section page route yet).
  def path
    "/#{slug}"
  end

  # Slugs from the root section down to this one, e.g. ["work", "painting", "oil"].
  def slug_path
    self_and_ancestors.reorder(:lft).pluck(:slug)
  end

  # Section data for Liquid templates (string keys), including its items as lightweight
  # links (SectionItem#to_liquid). Preload with `includes(:rich_text_description, items: :item)`.
  def to_liquid
    {
      "id" => id,
      "title" => title,
      "slug" => slug,
      "parent_id" => parent_id,
      "path" => path,
      "position" => position,
      "published" => published?,
      "hide_from_index" => hide_from_index?,
      "main" => main?,
      "description" => description.to_s,
      "description_text" => description.to_plain_text,
      "items" => items.map(&:to_liquid)
    }
  end

  private
    # Sluggable: all sections (a section's slug is a segment of its items' paths).
    def slug_scope
      Section.all
    end

    # Items of this section and of all its sub-sections (their paths include this slug).
    def refresh_materialized_paths
      @refresh_materialized_paths = false
      SectionItem.where(section_id: self_and_descendants.select(:id)).includes(:section, :item).find_each(&:refresh_materialized_path!)
    end

    def parent_is_not_self_or_descendant
      return unless parent && persisted?

      errors.add(:parent_id, "can't be the section itself or one of its sub-sections") if parent == self || parent.is_descendant_of?(self)
    end
end
