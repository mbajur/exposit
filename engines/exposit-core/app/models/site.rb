class Site < Exposit::Record
  HOSTNAME = /\A(?=.{1,253}\z)[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)*\z/

  has_many :nodes, dependent: :restrict_with_error
  has_many :media, dependent: :restrict_with_error
  has_many :texts, dependent: :restrict_with_error
  has_many :templates, dependent: :restrict_with_error
  has_many :users, dependent: :restrict_with_error

  belongs_to :home_resource, polymorphic: true, optional: true

  normalizes :title, with: ->(title) { title.strip }
  normalizes :domain, with: ->(domain) { normalize_host(domain) }

  validates :domain, presence: true, uniqueness: true, format: { with: HOSTNAME, allow_blank: true }
  validate :home_resource_belongs_to_site
  validate :home_resource_homepageable, if: -> { will_save_change_to_home_resource_id? || will_save_change_to_home_resource_type? }

  def self.normalize_host(host)
    host.to_s.strip.downcase.delete_suffix(".")
  end

  def self.for_host(host)
    find_by(domain: normalize_host(host))
  end

  def to_liquid
    custom.to_h.stringify_keys.merge("title" => title, "domain" => domain)
  end

  private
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
end
