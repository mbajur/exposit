class Exhibit < Node
  include HasBlocks
  include HasFormat

  def self.homepageable? = true

  def to_liquid
    super.merge("password_protected" => password.present?)
  end

  def can_have_children?
    true
  end
end
