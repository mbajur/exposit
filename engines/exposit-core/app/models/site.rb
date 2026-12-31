class Site < Exposit::Record
  HOSTNAME = /\A(?=.{1,253}\z)[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)*\z/

  WWW = "www.".freeze

  FAVICON_TYPES = %w[ image/png image/jpeg image/vnd.microsoft.icon image/svg+xml image/gif image/webp ].freeze
  MAX_FAVICON_SIZE = 1.megabyte

  has_many :nodes, dependent: :restrict_with_error
  has_many :media, dependent: :restrict_with_error
  has_many :texts, dependent: :restrict_with_error
  has_many :templates, dependent: :restrict_with_error
  has_many :users, dependent: :restrict_with_error
  has_many :visits, class_name: "Ahoy::Visit", dependent: :delete_all
  has_many :monthly_visit_totals, dependent: :delete_all

  belongs_to :home_resource, polymorphic: true, optional: true

  has_one_attached :favicon

  normalizes :title, with: ->(title) { title.strip }
  normalizes :domain, with: ->(domain) { normalize_host(domain) }

  before_validation :move_www_to_setting, if: :will_save_change_to_domain?

  validates :domain, presence: true, format: { with: HOSTNAME, allow_blank: true }
  validate :hosts_not_taken, if: :domain?
  validate :home_resource_belongs_to_site
  validate :home_resource_homepageable, if: -> { will_save_change_to_home_resource_id? || will_save_change_to_home_resource_type? }
  validate :favicon_type_and_size, if: -> { attachment_changes["favicon"] && favicon.attached? }

  def self.normalize_host(host)
    host.to_s.strip.downcase.delete_suffix(".")
  end

  # A site answers on its domain and on the www form of it.
  def self.for_host(host)
    host = normalize_host(host)
    find_by(domain: [ host, host.delete_prefix(WWW) ])
  end

  # Whether it's one of the two this site answers on.
  def host?(host)
    [ domain, "#{WWW}#{domain}" ].include?(self.class.normalize_host(host))
  end

  # The one host the website is shown on; its other one redirects here. The saved one, also while
  # rejected settings are shown again.
  def canonical_host
    redirect_to_www_in_database ? "#{WWW}#{domain_in_database}" : domain_in_database
  end

  # The node shown at a path. The chosen home page comes before nodes mounted at "/".
  def node_at(path)
    (home_resource if path == "/") || nodes.at_path(path)
  end

  # The saved favicon's, also while a rejected upload is pending: the association, unlike
  # favicon.blob, only changes on save.
  def favicon_url
    return unless (blob = favicon_attachment&.blob)

    Rails.application.routes.url_helpers.site_favicon_path(blob.signed_id, blob.filename)
  end

  def stats
    Site::Stats.new(self)
  end

  def to_liquid
    Site::Drop.new(self)
  end

  private
    # Typing www.x means the site should be at www.x. Not for www.com and the like.
    def move_www_to_setting
      bare = domain.to_s.delete_prefix(WWW)
      return if bare == domain || bare.exclude?(".")

      self.domain = bare
      self.redirect_to_www = true
    end

    def hosts_not_taken
      hosts = [ domain, "#{WWW}#{domain}", domain.delete_prefix(WWW) ]
      errors.add(:domain, :taken) if Site.where.not(id: id).exists?(domain: hosts)
    end

    def home_resource_belongs_to_site
      if home_resource && home_resource.site_id != id
        errors.add(:home_resource, "must be a page of this site")
      end
    end

    def home_resource_homepageable
      if home_resource.respond_to?(:homepageable?) && !home_resource.homepageable?
        errors.add(:home_resource, "can't be a #{home_resource.model_name.human.downcase}")
      end
    end

    def favicon_type_and_size
      if FAVICON_TYPES.exclude?(favicon.content_type)
        errors.add(:favicon, "must be a PNG, JPG, ICO, SVG, GIF or WebP image")
      elsif favicon.byte_size > MAX_FAVICON_SIZE
        errors.add(:favicon, "is too large (max #{MAX_FAVICON_SIZE / 1.megabyte} MB)")
      end
    end
end
