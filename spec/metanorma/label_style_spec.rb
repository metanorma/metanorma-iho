# frozen_string_literal: true

require "spec_helper"

require "kaleidl"
require "metanorma/html"

RSpec.describe "the IHO LADL label-style profile" do
  it "loads and carries its style name" do
    path = File.expand_path("../../lib/metanorma/iho/label_style.lml", __dir__)
    profile = Kaleidl.load_profile(path).to_h
    style = profile["instances"].find { |i| i["type"] == "LabelStyle" }
    expect(style["properties"]["name"]).to eq("Iho Label Style")
  end

  it "resolves through the flavor gem's label style path" do
    path = File.expand_path("../../lib/metanorma/iho/label_style.lml", __dir__)
    expect(Metanorma::Html::LabelProfile.path_for("iho")).to eq(path)
  end

  it "declares its style's labellers" do
    path = File.expand_path("../../lib/metanorma/iho/label_style.lml", __dir__)
    style = Kaleidl.load_profile(path).to_h["instances"]
      .find { |i| i["type"] == "LabelStyle" }
    expect(style["properties"]["labellers"]).to include(
      "id:clause_labeller", "id:subclause_labeller", "id:annex_labeller",
      "id:clause_figure_labeller", "id:clause_table_labeller",
      "id:clause_formula_labeller", "id:note_labeller"
    )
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

  # isodoc's own number for a subfigure is 1, 2, not a, b.
  it "numbers subfigures 1, 2 within their figure" do
    path = File.expand_path("../../lib/metanorma/iho/label_style.lml", __dir__)
    subfigures = %w[s1 s2].map do |id|
      { "id" => id, "type" => "subfigure", "children" => [] }
    end
    tree = {
      "id" => "doc", "type" => "document", "context" => "DocumentContext",
      "children" => [{ "id" => "f1", "type" => "figure",
                       "children" => subfigures }]
    }
    labels = Kaleidl::Engine.new(Kaleidl.load_profile(path)).label(tree)
      .labels_by_element_id

    expect(%w[s1 s2].map { |id| labels[id].sequence_value }).to eq(%w[1 2])
  end

  # isodoc joins an asset to its clause or annex with "-", and a subfigure
  # to its figure likewise, while clauses stay dotted ("A.1").
  it "joins figure and subfigure numbers with hyphens in clauses and annexes" do
    path = File.expand_path("../../lib/metanorma/iho/label_style.lml", __dir__)
    node = lambda do |id, type, children = [], context = nil|
      { "id" => id, "type" => type, "children" => children,
        "context" => context }.compact
    end
    figure = lambda do |id|
      node.call(id, "figure", [node.call("#{id}a", "subfigure")])
    end
    annex_clause = node.call("a1", "clause", [figure.call("f4")],
                             "AnnexClauseContext")
    annex = node.call("a", "annex",
                      [figure.call("f3"), node.call("t", "table"),
                       node.call("q", "formula"), annex_clause],
                      "AnnexContext")
    clauses = %w[1 2].map do |n|
      node.call("c#{n}", "clause", [figure.call("f#{n}")], "ClauseContext")
    end
    tree = node.call("doc", "document", clauses + [annex], "DocumentContext")
    labels = Kaleidl::Engine.new(Kaleidl.load_profile(path)).label(tree)
      .labels_by_element_id
    printed = %w[f1 f1a f2 f2a a1 f3 f3a f4 f4a t q].to_h do |id|
      [id, [labels[id].value, labels[id].reference]]
    end

    expect(printed).to eq(
      "f1" => ["Figure 1-1", "Figure 1-1"],
      "f1a" => ["Figure 1-1-1", "Figure 1-1-1"],
      "f2" => ["Figure 2-1", "Figure 2-1"],
      "f2a" => ["Figure 2-1-1", "Figure 2-1-1"],
      "a1" => ["A.1", "A.1"],
      "f3" => ["Figure A-1", "Figure A-1"],
      "f3a" => ["Figure A-1-1", "Figure A-1-1"],
      "f4" => ["Figure A-2", "Figure A-2"],
      "f4a" => ["Figure A-2-1", "Figure A-2-1"],
      "t" => ["Table A-1", "Table A-1"],
      "q" => ["(A-1)", "Formula (A-1)"],
    )
    expect(%w[f1a f2a f3a f4a].map { |id| labels[id].hierarchical })
      .to eq(%w[1-1-1 2-1-1 A-1-1 A-2-1])
  end
end
