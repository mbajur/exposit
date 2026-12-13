class Setting < Exposit::Record
  SINGLETON_ID = 1

  belongs_to :home_resource, polymorphic: true, optional: true

  normalizes :title, with: ->(title) { title.strip }

  # Not created on read, so public pages never write.
  def self.instance
    find_by(id: SINGLETON_ID) || new(id: SINGLETON_ID)
  end

  def to_liquid
    custom.to_h.stringify_keys.merge("title" => title)
  end
end
