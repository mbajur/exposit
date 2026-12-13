# `home` is stored as Setting#home_resource and applied on save.
module Homeable
  extend ActiveSupport::Concern

  included do
    has_one :home_setting, class_name: "Setting", as: :home_resource, inverse_of: :home_resource, dependent: :nullify
    after_save :apply_home, unless: -> { @home.nil? }
  end

  def home
    @home.nil? ? home_setting.present? : @home
  end
  alias_method :home?, :home

  def home=(value)
    @home = ActiveModel::Type::Boolean.new.cast(value) || false
  end

  private
    def apply_home
      setting = Setting.instance
      if @home
        setting.update!(home_resource: self)
      elsif setting.home_resource_type == self.class.polymorphic_name && setting.home_resource_id == id
        setting.update!(home_resource: nil)
      end
    ensure
      @home = nil
      association(:home_setting).reset
    end
end
