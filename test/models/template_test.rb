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

  test "paginate takes an array, a size and a window size" do
    [ "page.blocks by 24", "page.blocks by options.per_page", "nodes by 5", "nodes.first.blocks by 5", "nodes[0].blocks by 5", "page.blocks",
      "page.blocks by 5, window_size: 2", "page.blocks by 5 window_size: options.window" ].each do |markup|
      assert_empty layout_errors("{% paginate #{markup} %}{% endpaginate %}"), markup
    end
  end

  test "paginate with wrong syntax is an error in the editor" do
    [ "", "by 5", "page.blocks by", "page.blocks 5", "page.blocks, 5", "page.blocks by 5 5", "page.blocks by 5,", "page.blocks by 5, size: 2",
      "page.blocks by: 5", "page.blocks | reverse by 5", "'page.blocks' by 5", "(1..5) by 2", "5 by 5", "page['blocks'] by 5", "page.blocks by %" ].each do |markup|
      assert_equal [ "is not valid Liquid: Syntax error in 'paginate' - Valid syntax: paginate page.blocks by 24" ],
        layout_errors("{% paginate #{markup} %}{% endpaginate %}"), markup
    end
    assert_match(/'paginate' tag was never closed/, layout_errors("{% paginate page.blocks by 5 %}").sole)
  end

  test "option tags and formats inside paginate are still reported" do
    assert_match(/option tags outside a format block/, layout_errors(%({% format "default" %}{% paginate page.blocks by 5 %}{% option_text "a" %}{% endpaginate %}{% endformat %})).sole)
    assert_match(/must be at the top level/, layout_errors(%({% paginate page.blocks by 5 %}{% format "default" %}{% endformat %}{% endpaginate %})).sole)
  end

  private
    def layout_errors(layout)
      Template.new(name: "T", layout: layout).tap(&:validate).errors[:layout]
    end

    def option_from(tag)
      Template.new(layout: %({% format "default" %}#{tag}{% endformat %})).format_for("default").option_definitions.sole
    end
end
