# URL slug generated from the title: "Sunset" -> "sunset", or "sunset-2", "sunset-3"… when
# taken. It's kept when the title changes, so public paths (SectionItem#materialized_path)
# stay stable. Including models define `slug_scope`: the records the slug must be unique
# among (e.g. exhibits in the same section).
module Sluggable
  extend ActiveSupport::Concern

  # Would clash with app routes or read as actions when used as a path segment.
  RESERVED_WORDS = %w[new edit index session login logout users admin stylesheets assets
    javascripts images studio rails uploads up cable].freeze

  FORMAT = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/

  included do
    before_validation :generate_slug, if: -> { slug.blank? }

    validates :slug, presence: true, format: { with: FORMAT, allow_blank: true },
      exclusion: { in: RESERVED_WORDS, message: "is reserved" }
    validate :slug_unique_in_scope
  end

  private
    def generate_slug
      base = title.to_s.parameterize.presence or return
      self.slug = slug_candidates(base).find { |candidate| !slug_taken?(candidate) }
    end

    # "base", "base-2", "base-3", … (a reserved base starts at "base-2").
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
