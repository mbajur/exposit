# `home` is stored as Site#home_resource and applied on save.
module Homeable
  extend ActiveSupport::Concern

  included do
    has_one :home_site, class_name: "Site", as: :home_resource, inverse_of: :home_resource, dependent: :nullify
    after_save :apply_home, unless: -> { @home.nil? }
  end

  def home
    @home.nil? ? home_site.present? : @home
  end
  alias_method :home?, :home

  def home=(value)
    @home = ActiveModel::Type::Boolean.new.cast(value) || false
  end

  private
    def apply_home
      if @home
        site.update!(home_resource: self)
      elsif site.home_resource_type == self.class.polymorphic_name && site.home_resource_id == id
        site.update!(home_resource: nil)
      end
    ensure
      @home = nil
      association(:home_site).reset
    end
end
