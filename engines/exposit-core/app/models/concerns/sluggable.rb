# Including models define `slug_scope`.
module Sluggable
  extend ActiveSupport::Concern

  RESERVED_WORDS = %w[new edit index session login logout users admin stylesheets assets
    javascripts images studio rails uploads up cable].freeze

  FORMAT = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/

  included do
    # The slug follows the title (so a renamed node's path, and its descendants', change with it)
    # unless a slug is given in the same save.
    before_validation :generate_slug, if: -> { slug.blank? || (will_save_change_to_title? && !will_save_change_to_slug?) }

    validates :slug, presence: true, format: { with: FORMAT, allow_blank: true },
      exclusion: { in: RESERVED_WORDS, message: "is reserved" }
    validate :slug_unique_in_scope
  end

  private
    def generate_slug
      base = title.to_s.parameterize.presence or return
      self.slug = slug_candidates(base).find { |candidate| !slug_taken?(candidate) }
    end

    def slug_candidates(base)
      Enumerator.produce(1, &:succ).lazy.map { |n| n == 1 ? base : "#{base}-#{n}" }
    end

    def slug_taken?(candidate)
      RESERVED_WORDS.include?(candidate) || other_records_in_slug_scope.exists?(slug: candidate)
    end

    def slug_unique_in_scope
      errors.add(:slug, :taken) if slug.present? && other_records_in_slug_scope.exists?(slug: slug)
    end

    def other_records_in_slug_scope
      persisted? ? slug_scope.where.not(id: id) : slug_scope
    end
end
