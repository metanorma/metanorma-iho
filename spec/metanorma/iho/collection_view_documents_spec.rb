# frozen_string_literal: true

require "spec_helper"
require "metanorma/iho/html"

RSpec.describe Metanorma::Iho do
  def compile(lang, attrs = {}, body:)
    Metanorma::Registry.instance.register(Metanorma::Iho::Processor)
    header = [
      "= Regulations of the IHO for International (INT) Charts and " \
      "Chart Specifications of the IHO",
      ":docfile: test.adoc",
      ":nodoc:",
      ":novalid:",
      ":series: S",
      ":docnumber: 4",
      ":doctype: regulation",
      ":edition: 4.10.0",
      ":language: #{lang}",
      ":published-date: 2026-03-01",
      ":copyright-year: 2026",
      ":status: in-force",
      ":committee: hssc",
      ":workgroup: ncwg",
      ":mn-document-class: iho",
    ]
    attrs.each { |key, value| header << ":#{key}: #{value}" }
    doc = [header.join("\n"), "", body].join("\n")
    Asciidoctor.convert(doc, backend: :iho, header_footer: true)
  end

  def noko(xml)
    doc = Nokogiri::XML(xml)
    doc.remove_namespaces!
    doc
  end

  def titles(doc)
    doc.xpath("//bibdata/title").to_h do |title|
      ["#{title['type']}:#{title['language']}", title.text]
    end
  end

  let(:section_body) do
    <<~BODY
      == Section 100 - General

      [[A-101]]
      === A-101 Purpose of International Charts

      [[A-101.1]]
      ==== A-101.1

      See <<A-101>> and <<B-110>>.

      [[B-110]]
      === B-110 Standardization levels

      Text.
    BODY
  end

  let(:attrs) do
    { "partnumber" => "A", "title" => "Main title",
      "title-part" => "Part title" }
  end

  it "keeps the same source anchors and identities across locale variants" do
    docs = %w[en fr es].to_h do |lang|
      [lang, noko(compile(lang, attrs, body: section_body))]
    end

    anchors = docs.transform_values do |doc|
      doc.xpath("//sections//clause/@anchor").map(&:value).sort
    end
    expect(anchors["en"]).to include("A-101", "A-101.1", "B-110")
    expect(anchors.values.uniq.length).to eq(1)

    docids = docs.transform_values do |doc|
      doc.at("//bibdata/docidentifier[@primary='true']")&.text
    end
    expect(docids.values.uniq).to eq(["S-4 Part A"])

    targets = docs.transform_values do |doc|
      doc.xpath("//xref/@target").map(&:value).sort
    end
    expect(targets.values.uniq.length).to eq(1)
    expect(targets["fr"]).to include("A-101", "B-110")
  end

  it "emits localized part labels and title languages from the document " \
     "locale" do
    docs = %w[en fr es].to_h do |lang|
      [lang, noko(compile(lang, attrs, body: section_body))]
    end

    expect(titles(docs["en"])["title-part:en"]).to eq("Part A: Part title")
    expect(titles(docs["fr"])["title-part:fr"]).to eq("Partie A: Part title")
    expect(titles(docs["es"])["title-part:es"]).to eq("Parte A: Part title")

    expect(titles(docs["en"])["title-main:en"]).to eq("Main title")
    expect(titles(docs["fr"])["title-main:fr"]).to eq("Main title")
    expect(titles(docs["es"])["title-main:es"]).to eq("Main title")

    expect(titles(docs["en"])["main:en"])
      .to eq("Main title, Part A: Part title")
    expect(titles(docs["fr"])["main:fr"])
      .to eq("Main title, Partie A: Part title")
    expect(titles(docs["es"])["main:es"])
      .to eq("Main title, Parte A: Part title")

    expect(titles(docs["fr"])["title-part-prefix:fr"]).to start_with("Partie")
    expect(titles(docs["es"])["title-part-prefix:es"]).to start_with("Parte")
  end

  it "parses the converted views into the real IHO document model" do
    xml = compile("fr", attrs, body: section_body)
    root = Metanorma::Iho::Document::Root.from_xml(xml)

    expect(root).to be_a(Metanorma::Iho::Document::Root)
    expect(root.to_xml).to include('anchor="A-101"')
    expect(root.to_xml).to include('anchor="B-110"')
  end

  it "emits the same section-level update units in every locale" do
    body = <<~BODY
      [update-unit=B-400]
      == Section 400

      Text.

      [update-unit=B-500]
      == Section 500

      Text.
    BODY
    relations = %w[en fr es].to_h do |lang|
      doc = noko(compile(lang, { "partnumber" => "B" }, body: body))
      urls = doc.xpath(
        "//bibdata/relation[@type='hasPart']/bibitem/" \
        "docidentifier[@type='URN']",
      ).map(&:text)
      [lang, urls]
    end

    expect(relations.values.uniq.length).to eq(1)
    expect(relations["en"]).to eq(
      [
        "urn:mrn:iho:pub:spec:s4:part-B:spec-400",
        "urn:mrn:iho:pub:spec:s4:part-B:spec-500",
      ],
    )
  end

  it "selects the title matching the document language from trilingual " \
     "bibdata" do
    xml = Nokogiri::XML(<<~XML)
      <metanorma xmlns="https://www.metanorma.org/ns/standoc">
        <bibdata type="standard">
          <title type="main" language="en">English Title</title>
          <title type="main" language="fr">Titre français</title>
          <title type="title-part" language="en">Part A: English</title>
          <title type="title-part" language="fr">Partie A: Français</title>
        </bibdata>
      </metanorma>
    XML

    fr = Metanorma::Iho::Presentation::Metadata.new("fr", "Latn", nil,
                                   Metanorma::I18n.new("fr", "Latn"))
    en = Metanorma::Iho::Presentation::Metadata.new("en", "Latn", nil,
                                   Metanorma::I18n.new("en", "Latn"))
    es = Metanorma::Iho::Presentation::Metadata.new("es", "Latn", nil,
                                   Metanorma::I18n.new("es", "Latn"))

    expect(fr.localized_title(xml, "main").text).to eq("Titre français")
    expect(fr.localized_title(xml, "title-part").text)
      .to eq("Partie A: Français")
    expect(en.localized_title(xml, "main").text).to eq("English Title")
    expect(es.localized_title(xml, "main").text).to eq("English Title")
  end

  it "renders the document locale's edition label on the cover" do
    xml = compile("fr", attrs, body: section_body)
    pres = Metanorma::Iho::Presentation::XMLConvert.new({})
      .convert("test", xml, true)
    doc = Metanorma::Iho::Document::Root.from_xml(pres)
    html = Metanorma::Html::Generator.generate(doc)

    expect(html).to include("Édition 4.10.0")
  end
end
