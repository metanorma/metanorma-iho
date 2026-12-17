# frozen_string_literal: true

require "spec_helper"

module CollectionModelSupport
  def self.available?
    return true if defined?(Metanorma::Document::Collection::Graph)

    require "metanorma/document/collection"
    defined?(Metanorma::Document::Collection::Graph)
  rescue LoadError
    false
  end
end

RSpec.describe Metanorma::Iho::ViewPresenter do
  before do
    skip "metanorma-document collection model is not available" \
      unless CollectionModelSupport.available?
  end

  let(:fixture_dir) do
    File.expand_path("../../fixtures/iho/s4-views", __dir__)
  end
  let(:graph) do
    Metanorma::Document::Collection::Graph.from_yaml(
      File.read(File.join(fixture_dir, "collection-graph.yaml")),
    )
  end
  let(:config) do
    Metanorma::Document::Collection::RenderingConfiguration.from_yaml(
      File.read(File.join(fixture_dir, "rendering-config.yaml")),
    )
  end
  let(:presenter) { described_class.new }

  def presentations_for(view_name)
    config.view(view_name).entries(graph).map do |entry|
      presenter.present(entry, graph: graph)
    end
  end

  def canonical_ends_with?(presentation, suffix)
    presentation.canonical_identity.end_with?(suffix)
  end

  it "loads the S-4 fixture through the real collection model" do
    expect(graph).to be_a(Metanorma::Document::Collection::Graph)
    expect(graph.validate).to be_valid
    expect(config.view("leaf-pages")).not_to be_nil
    expect(config.view("part-documents")).not_to be_nil
    expect(config.view("complete-edition")).not_to be_nil
    expect(config.view("records-of-updates")).not_to be_nil
  end

  it "provides the profile references the view configuration names" do
    names = config.profiles.map(&:name)
    expect(names).to include("site-web", "print-pdf")
    names.each do |name|
      expect(presenter.profile.profile(name))
        .not_to be_nil, "missing profile #{name}"
    end
  end

  it "projects a valid site model with the flavor profile reference" do
    skip "metanorma/document site model is not available" \
      unless defined?(Metanorma::Document::SiteModel)

    site = config.site
    model = Metanorma::Document::SiteModel.build(
      graph: graph,
      view: config.view("site-pages"),
      layout: config.layout("site-routes"),
      site: site,
      profile: presenter.profile.profile("site-web"),
    )

    expect(model).to be_valid
    expect(model.consistency_diagnostics).to be_empty
    expect(model.profiles.map(&:name)).to include("site-web")
    expect(model.routes.map(&:path))
      .to include("/s4-en/edition-4-10-0-en.html")
    expect(model.view_entries.length)
      .to eq(config.view("site-pages").entries(graph).length)
  end

  it "derives a shared leaf Section title, numbering, anchor and address " \
     "from the model across locales" do
    leaves = presentations_for("leaf-pages")
    section = leaves.select do |pres|
      pres.presentation_kind == "section" &&
        canonical_ends_with?(pres, ":part:a:section:100")
    end

    expect(section.map(&:locale)).to contain_exactly("en", "fr", "es")
    expect(section.map(&:title).uniq).to eq(["Section 100 - General"])
    expect(section.map(&:numbering).uniq).to eq(["100"])
    expect(section.map(&:anchor).uniq.length).to eq(1)
    expect(section.map(&:address).uniq.length).to eq(1)
    expect(section.map(&:canonical_identity).uniq.length).to eq(1)
    expect(section.to_h { |pres| [pres.locale, pres.label] })
      .to eq("en" => "Section", "fr" => "Section", "es" => "Sección")
  end

  it "derives shared clause anchors and authored numbering across " \
     "locale variants" do
    query = Metanorma::Document::Collection::NodeQuery.new(kind: "clause")
    view = Metanorma::Document::Collection::View.new(
      name: "clauses", query: query,
    )
    clauses = view.entries(graph).map do |entry|
      presenter.present(entry, graph: graph)
    end
    a101 = clauses.select do |pres|
      canonical_ends_with?(pres, ":clause:A-101")
    end

    expect(a101.map(&:locale)).to contain_exactly("en", "fr", "es")
    expect(a101.map(&:anchor).uniq).to eq(["A-101"])
    expect(a101.map(&:numbering).uniq).to eq(["A-101"])
    expect(a101.map(&:address).uniq.length).to eq(1)
    expect(a101.map(&:title).uniq)
      .to eq(["A-101 Purpose of International Charts"])
  end

  it "derives appendix labels from the node role across locales" do
    appendix = presentations_for("leaf-pages").find do |pres|
      pres.presentation_kind == "appendix"
    end

    expect(appendix).not_to be_nil
    expect(appendix.numbering).to eq("A")
    expect(appendix.anchor)
      .to eq("urn:ihO:std:ihO:S-4:part:c:section:appendix-a")
    expect(appendix.label).to eq("Appendix")
    expect(appendix.title)
      .to eq("Appendix A - Style Sheet (Portion of INT Chart 402)")
  end

  it "derives Part titles and labels from partnumber and locale context" do
    parts = presentations_for("part-documents").select do |pres|
      canonical_ends_with?(pres, ":part:a")
    end

    expect(parts.map(&:locale)).to contain_exactly("en", "fr", "es")
    titles = parts.to_h { |pres| [pres.locale, pres.title] }
    expect(titles["en"])
      .to eq("Part A: Regulations of the IHO for International (INT) Charts")
    expect(titles["fr"])
      .to eq("Partie A: Regulations of the IHO for International (INT) Charts")
    expect(titles["es"])
      .to eq("Parte A: Regulations of the IHO for International (INT) Charts")
    expect(parts.map(&:label).sort).to eq(%w[Part Partie Parte].sort)
    expect(parts.map(&:numbering).uniq).to eq(["A"])
    expect(parts.map(&:anchor).uniq).to eq(["urn:ihO:std:ihO:S-4:part:a"])
    expect(parts.map { |pres| pres.metadata["variant"]["locale"] })
      .to contain_exactly("en", "fr", "es")
    expect(parts.first.metadata["metadata"]["partnumber"]).to eq("A")
  end

  it "derives complete Edition titles from edition context across locales" do
    editions = presentations_for("complete-edition")

    expect(editions.length).to eq(3)
    expect(editions.map(&:canonical_identity).uniq)
      .to eq(["urn:ihO:std:ihO:S-4:edition:4.10.0"])
    expect(editions.map(&:anchor).uniq)
      .to eq(["urn:ihO:std:ihO:S-4:edition:4.10.0"])
    expect(editions.map(&:edition).uniq).to eq(["4.10.0"])
    titles = editions.to_h { |pres| [pres.locale, pres.title] }
    expect(titles["en"]).to start_with("Edition 4.10.0 — Regulations")
    expect(titles["fr"]).to start_with("Édition 4.10.0 — Règlement")
    expect(titles["es"]).to start_with("Edición 4.10.0 — Reglamento")
    expect(editions.to_h { |pres| [pres.locale, pres.label] })
      .to eq("en" => "Edition", "fr" => "Édition", "es" => "Edición")
  end

  it "resolves cross-document Edition links to the locale's Part view" do
    editions = presentations_for("complete-edition")
    fr = editions.find { |pres| pres.locale == "fr" }
    part_links = fr.links.select { |link| link.type == "contains" }
    part_a = part_links.find do |link|
      link.canonical_identity == "urn:ihO:std:ihO:S-4:part:a"
    end

    expect(part_links.map(&:target))
      .to contain_exactly("part-a-fr", "part-c-fr")
    expect(part_a).not_to be_nil
    expect(part_a.target).to eq("part-a-fr")
    expect(part_a.locale).to eq("fr")
    expect(part_a.anchor).to eq("urn:ihO:std:ihO:S-4:part:a")
    expect(part_a.title)
      .to eq("Partie A: Regulations of the IHO for International (INT) Charts")
  end

  it "carries shared identity, aliases and variant metadata on an entry" do
    query = Metanorma::Document::Collection::NodeQuery.new(kind: "clause")
    entry = Metanorma::Document::Collection::View.new(
      name: "clauses", query: query,
    ).entries(graph).find { |item| item.node.id == "clause-A-101-en" }
    presented = presenter.present(entry, graph: graph)

    expect(presented.aliases).to contain_exactly("A-101")
    expect(presented.metadata["canonical"])
      .to eq("urn:ihO:std:ihO:S-4:clause:A-101")
    expect(presented.metadata["aliases"]).to contain_exactly("A-101")
    expect(presented.metadata["content_hash"]).to start_with("sha256:")
    expect(presented.metadata["variant"]).to include(
      "locale" => "en", "edition" => "4.10.0",
    )
    expect(presented.metadata["metadata"]).to include(
      "anchor" => "A-101", "number" => "A-101",
    )
    expect(presented.labels["clause"]).to eq("Clause")
  end

  it "derives Records of Updates titles and links from record metadata" do
    records = presentations_for("records-of-updates")
    expect(records.length).to eq(1)

    record = records.first
    expect(record.kind).to eq("update-record")
    expect(record.label).to eq("Record of updates")
    expect(record.title).to eq("Record of updates: A-204 (4.5.0)")
    expect(record.numbering).to eq("11")
    expect(record.canonical_identity)
      .to eq("urn:ihO:std:ihO:S-4:part:a:update-record:a-204-4-5-0")

    amends = record.links.find { |link| link.type == "amends" }
    expect(amends).not_to be_nil
    expect(amends.target).to eq("clause-A-204-en")
    expect(amends.canonical_identity)
      .to eq("urn:ihO:std:ihO:S-4:clause:A-204")
    expect(amends.anchor).to eq("A-204")
    expect(amends.locale).to eq("en")
  end

  it "resolves amends links to the same-locale target variant" do
    entry = config.view("records-of-updates").entries(graph).first
    localised = presenter.present(entry, graph: graph, locale: "fr")

    expect(localised.locale).to eq("fr")
    expect(localised.label).to eq("Relevé des mises à jour")
    expect(localised.title)
      .to eq("Relevé des mises à jour: A-204 (4.5.0)")

    amends = localised.links.find { |link| link.type == "amends" }
    expect(amends.target).to eq("clause-A-204-fr")
    expect(amends.canonical_identity)
      .to eq("urn:ihO:std:ihO:S-4:clause:A-204")
    expect(amends.anchor).to eq("A-204")
    expect(amends.locale).to eq("fr")
  end

  it "resolves cross-view outgoing links in the entry's locale" do
    entry = config.view("leaf-pages").entries(graph).find do |item|
      item.node.id == "part-a-section-100-fr"
    end
    presented = presenter.present(entry, graph: graph)
    contains = presented.links.select { |link| link.type == "contains" }

    expect(contains.map(&:target))
      .to include("clause-A-101-fr", "clause-A-102-fr")
    expect(contains.map(&:locale).uniq).to eq(["fr"])
    expect(contains.map(&:anchor)).to include("A-101", "A-102")
  end

  it "presents a node directly with the same derived context" do
    node = graph.node_by_id("part-a-fr")
    presented = presenter.present_node(node, graph: graph)

    expect(presented.locale).to eq("fr")
    expect(presented.title)
      .to eq("Partie A: Regulations of the IHO for International (INT) Charts")
    expect(presented.canonical_identity)
      .to eq("urn:ihO:std:ihO:S-4:part:a")
    expect(presented.links.map(&:type)).to include("contains")
  end

  it "keeps anchors and identities identical across locale variants" do
    views = %w[leaf-pages part-documents complete-edition]
    presentations = views.flat_map do |view|
      presentations_for(view)
    end
    grouped = presentations.group_by do |pres|
      [pres.presentation_kind, pres.canonical_identity]
    end

    shared = grouped.select { |_, group| group.length > 1 }
    expect(shared).not_to be_empty
    shared.each_value do |group|
      expect(group.map(&:anchor).uniq.length).to eq(1)
      expect(group.map(&:address).uniq.length).to eq(1)
      expect(group.map(&:numbering).uniq.length).to eq(1)
    end
  end
end
