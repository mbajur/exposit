# Site-wide settings, stored as a single row (enforced by a check constraint on id = 1).
#
# Built-in settings are columns (`title`); settings registered by templates live in the
# `custom` json column (name => value).
class Setting < ApplicationRecord
  SINGLETON_ID = 1

  # The record shown as the site's home page (Section or Exhibit, see Homeable).
  belongs_to :home_resource, polymorphic: true, optional: true

  normalizes :title, with: ->(title) { title.strip }

  # The settings row; an unsaved one with defaults until settings are first saved (reading
  # settings, e.g. on public pages, never writes).
  def self.instance
    find_by(id: SINGLETON_ID) || new(id: SINGLETON_ID)
  end

  # All settings for Liquid templates (`{{ settings.title }}`): custom settings flattened
  # in, with built-in settings taking precedence on name clashes.
  def to_liquid
    custom.to_h.stringify_keys.merge("title" => title)
  end
end
