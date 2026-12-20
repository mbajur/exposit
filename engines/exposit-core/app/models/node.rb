class Node < Exposit::Record
  TYPES = %w[ Exhibit Link FileNode ].freeze

  # Before Sluggable, so the site is assigned before the slug is generated.
  belongs_to :site, default: -> { Current.site }

  include Sluggable
  include Homeable

  acts_as_nested_set scope: :site_id, order_column: :position, dependent: :restrict_with_error
  positioned on: :site

  has_rich_text :description

  validates :title, presence: true
  validates :type, inclusion: { in: TYPES, message: "must be one of: #{TYPES.join(', ')}" }
  validate :parent_is_not_self_or_descendant
  validate :parent_in_same_site

  # awesome_nested_set reloads the record after a move, clearing saved_changes, so whether
  # descendants need new paths is noted before saving.
  before_save :assign_materialized_path, if: -> { new_record? || slug_changed? || parent_id_changed? }
  before_save -> { @refresh_descendant_paths = persisted? && (slug_changed? || parent_id_changed?) }
  after_save :refresh_descendant_paths, if: -> { @refresh_descendant_paths }

  scope :published, -> { where(published: true) }

  class_attribute :custom_data_attributes, instance_writer: false, default: []

  def self.custom_data(*names)
    store_accessor :custom_data, *names
    self.custom_data_attributes += names.map(&:to_sym)
  end

  # What a node type supports. Off here; HasBlocks and HasFormat switch them on, and a type can
  # override any of them (def self.homepageable? = true).
  def self.has_blocks? = false
  def self.has_format? = false
  def self.homepageable? = false
  delegate :has_blocks?, :has_format?, :homepageable?, to: :class

  def self.types
    TYPES.map(&:constantize)
  end

  def self.type_class(type)
    TYPES.include?(type) ? type.constantize : nil
  end

  # [node, depth] pairs, depth-first.
  def self.tree(nodes = order(:position))
    by_parent = nodes.group_by(&:parent_id)
    walk = ->(parent_id, depth) do
      by_parent.fetch(parent_id, []).flat_map { |node| [ [ node, depth ], *walk.(node.id, depth + 1) ] }
    end
    walk.(nil, 0)
  end

  def path
    materialized_path
  end

  def build_materialized_path
    "#{parent&.materialized_path}/#{slug}"
  end

  def to_liquid
    {
      "id" => id,
      "type" => type.underscore,
      "title" => title,
      "slug" => slug,
      "path" => path,
      "parent_id" => parent_id,
      "position" => position,
      "published" => published?,
      "hide_from_index" => hide_from_index?,
      "description" => description.to_s,
      "description_text" => description.to_plain_text,
      "custom_data" => custom_data.to_h.slice(*custom_data_attributes.map(&:to_s)),
      "created_at" => created_at&.iso8601,
      "updated_at" => updated_at&.iso8601
    }
  end

  def can_have_children?
    false
  end

  private
    def slug_scope
      Node.where(site_id: site_id, parent_id: parent_id)
    end

    def assign_materialized_path
      self.materialized_path = build_materialized_path
    end

    def refresh_descendant_paths
      @refresh_descendant_paths = false
      # This copy's lft/rgt go stale when children are added through other objects, which would hide them.
      reload_nested_set
      paths = { id => materialized_path }
      descendants.reorder(:lft).each do |node|
        paths[node.id] = "#{paths.fetch(node.parent_id)}/#{node.slug}"
        node.update_column(:materialized_path, paths[node.id])
      end
    end

    def parent_is_not_self_or_descendant
      return unless parent && persisted?

      errors.add(:parent_id, "can't be the node itself or one of its children") if parent == self || parent.is_descendant_of?(self)
    end

    def parent_in_same_site
      errors.add(:parent_id, "must be a page of the same site") if parent && parent.site_id != site_id
    end
end
