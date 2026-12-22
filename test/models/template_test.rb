require "test_helper"

class TemplateTest < ActiveSupport::TestCase
  test "option_rich_text declares a rich text option" do
    option = option_from(%({% option_rich_text "intro_text" %}))

    assert_equal [ "intro_text", :rich_text, "Intro text", "" ], [ option.name, option.type, option.label, option.default ]
  end

  test "option_rich_text takes a default and a label" do
    option = option_from(%({% option_rich_text "intro", default: "<p>Hi</p>", label: "Introduction" %}))

    assert_equal [ "<p>Hi</p>", "Introduction" ], [ option.default, option.label ]
  end

  test "option_rich_text takes no positional values" do
    template = Template.new(name: "T", layout: %({% format "default" %}{% option_rich_text "intro", "a" %}{% endformat %}))

    assert_not template.valid?
    assert_match(/option_rich_text: takes only a name and keyword arguments/, template.errors[:layout].to_sentence)
  end

  private
    def option_from(tag)
      Template.new(layout: %({% format "default" %}#{tag}{% endformat %})).format_for("default").option_definitions.sole
    end
end
