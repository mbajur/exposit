class Exhibit < Node
  include HasBlocks
  include HasFormat

  def self.homepageable? = true

  def can_have_children?
    true
  end
end
