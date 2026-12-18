# frozen_string_literal: true

require "spec_helper"

require "kaleidl"

RSpec.describe "the IHO LADL label-style profile" do
  it "loads and carries its style name" do
    path = File.expand_path("../../lib/metanorma/iho/label_style.lml", __dir__)
    profile = Kaleidl.load_profile(path)
    style = profile["instances"].find { |i| i["type"] == "LabelStyle" }
    expect(style["properties"]["name"]).to eq("Iho Label Style")
  end

  # isodoc prints "Figure 2-1" for the first figure of clause 2.
  it "restarts figure, table and formula numbers in each clause" do
    path = File.expand_path("../../lib/metanorma/iho/label_style.lml", __dir__)
    clauses = %w[1 2].map do |n|
      assets = %w[figure table formula].map do |type|
        { "id" => "#{type}#{n}", "type" => type, "children" => [] }
      end
      { "id" => "c#{n}", "type" => "clause", "context" => "ClauseContext",
        "children" => assets }
    end
    tree = { "id" => "doc", "type" => "document",
             "context" => "DocumentContext", "children" => clauses }
    labels = Kaleidl::Engine.new(Kaleidl.load_profile(path)).label(tree)
      .labels_by_element_id

    expect(%w[figure2 table2 formula2].map { |id| labels[id].value })
      .to eq(["Figure 2-1", "Table 2-1", "(2-1)"])
  end
end
