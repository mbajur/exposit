class Exhibit < Node
  include HasBlocks
  include HasFormat

  def self.homepageable? = true

  def to_liquid
    ExhibitSerializer.new(self).to_h
  end

  def can_have_children?
    true
  end
end
