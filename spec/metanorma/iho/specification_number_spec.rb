# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

RSpec.describe Metanorma::Iho::SpecificationNumber do
  def semantic_xml(body, header = ":docnumber: 4\n:partnumber: B")
    Metanorma::Registry.instance.register(Metanorma::Iho::Processor)
    Asciidoctor.convert(<<~INPUT, backend: "iho", header_footer: true)
      = S-4 Regulations
      :committee: hssc
      :workgroup: ncwg
      :doctype: specification
      :novalid:
      #{header}

      #{body}
    INPUT
  end

  def parse(xml)
    Nokogiri::XML(xml).remove_namespaces!
  end

  def presentation_xml(semantic)
    Metanorma::Iho::Presentation::XMLConvert.new({}).convert("test", semantic, true)
  end

  def html(presentation)
    Dir.mktmpdir do |directory|
      path = File.join(directory, "test.html")
      Metanorma::Iho::Processor.new
        .output(presentation, "test.presentation.xml", path, :html)
      Nokogiri::HTML(File.read(path, encoding: "utf-8"))
    end
  end

  def headings(doc)
    doc.xpath("//sections//clause").to_h do |clause|
      title = clause.at("./title")
      [clause["anchor"], [clause["number"], title && visible_text(title)]]
    end
  end

  def visible_text(node)
    node.xpath(".//tab").each { |tab| tab.replace(" ") }
    node.text.gsub(/[[:space:]]+/, " ").strip
  end

  def presentation_headings(doc)
    doc.xpath("//sections//clause").to_h do |clause|
      [clause["anchor"], visible_text(clause.at("./fmt-title"))]
    end
  end

  def references(doc)
    doc.xpath("//clause[@anchor = 'refs']//fmt-xref").to_h do |xref|
      [xref["target"], visible_text(xref)]
    end
  end

  def part_body
    <<~BODY
      [[S400]]
      [update-unit=B-400]
      == Section 400 - Hydrography

      [[B-401]]
      === B-401 Levels of Detail

      [[tab]]
      .Depths
      |===
      | a
      |===

      [[B-401.2]]
      ==== B-401.2 Partial Depiction

      Text

      [[B-402]]
      === B-402 Generalization

      [[B-402.1]]
      ==== B-402.1

      First paragraph.

      Second paragraph.

      [[B-470]]
      === B-470 ((reserved, not currently used))

      [[B-421I]]
      === B-421(I) Use of the _Roman_ Alphabet

      [[plain]]
      === Bibliographic remarks

      Text

      [[refs]]
      === References

      <<S400>> <<B-401>> <<B-401.2>> <<B-402.1>> <<B-421I>> <<plain>> <<tab>>
    BODY
  end

  def semantic
    semantic_xml(part_body)
  end

  let(:semantic_headings) do
    {
      "S400" => ["400", "Hydrography"],
      "B-401" => ["B-401", "Levels of Detail"],
      "B-401.2" => ["B-401.2", "Partial Depiction"],
      "B-402" => ["B-402", "Generalization"],
      "B-402.1" => ["B-402.1", nil],
      "B-470" => ["B-470", "reserved, not currently used" * 2],
      "B-421I" => ["B-421(I)", "Use of the Roman Alphabet"],
      "plain" => [nil, "Bibliographic remarks"],
      "refs" => [nil, "References"],
    }
  end

  let(:rendered_headings) do
    {
      "S400" => "400 Hydrography",
      "B-401" => "B-401 Levels of Detail",
      "B-401.2" => "B-401.2 Partial Depiction",
      "B-402" => "B-402 Generalization",
      "B-402.1" => "B-402.1",
      "B-470" => "B-470 reserved, not currently used",
      "B-421I" => "B-421(I) Use of the Roman Alphabet",
      "plain" => "400.1 Bibliographic remarks",
      "refs" => "400.2 References",
    }
  end

  let(:rendered_references) do
    {
      "S400" => "Section 400",
      "B-401" => "B-401",
      "B-401.2" => "B-401.2",
      "B-402.1" => "B-402.1",
      "B-421I" => "B-421(I)",
      "plain" => "Clause 400.1",
      "tab" => "Table 400-1",
    }
  end

  it "moves the number from the title to the clause" do
    expect(headings(parse(semantic))).to eq(semantic_headings)
  end

  it "keeps the inline markup of the title" do
    title = parse(semantic).at("//clause[@anchor = 'B-421I']/title")
    expect(title.at("./em").text).to eq("Roman")
  end

  it "keeps the section titles of the hasPart relations" do
    titles = parse(semantic)
      .xpath("//bibdata/relation[@type = 'hasPart']/bibitem/title")
    expect(titles.map(&:text)).to eq(["Section 400 - Hydrography"])
  end

  it "renders the IHO number as the only number of a heading" do
    doc = parse(presentation_xml(semantic))
    expect(presentation_headings(doc)).to eq(rendered_headings)
  end

  it "renders the IHO number in cross-references" do
    doc = parse(presentation_xml(semantic))
    expect(references(doc)).to eq(rendered_references)
  end

  describe "HTML output" do
    def html_document
      html(presentation_xml(semantic))
    end

    it "renders the same numbers in headings" do
      headings = html_document.xpath("//h1 | //h2 | //h3")
      expect(headings.map { |heading| visible_text(heading) })
        .to include(*rendered_headings.except("B-402.1").values)
    end

    it "renders the same numbers in links" do
      links = html_document.xpath("//*[@id = 'refs']//a")
      expect(links.map { |link| visible_text(link) })
        .to include(*rendered_references.values)
    end

    it "renders a number without a title in line with the text" do
      clause = html_document.at("//*[@id = 'B-402.1']")
      expect(visible_text(clause)).to start_with("B-402.1 First paragraph.")
    end
  end

  it "reads the section number before a title that starts with markup" do
    doc = parse(semantic_xml("== Section 400 - _Hydro_ graphy\n\nText"))
    expect(headings(doc).values).to eq([["400", "Hydro graphy"]])
  end

  it "keeps explicit numbers of top-level clauses and annexes" do
    doc = parse(presentation_xml(semantic_xml(<<~BODY, ":docnumber: 57")))
      [number=B-401]
      == First

      [appendix,number=B-501]
      == Annex
    BODY
    labels = doc.xpath("//sections/clause/fmt-title | //annex/fmt-title")
      .map { |title| visible_text(title) }
    expect(labels).to match([/\AB-401 First/, /\AAnnex B-501/])
  end

  { "fr" => "Section", "es" => "Sección" }.each do |language, word|
    it "reads the section number in a title in language #{language}" do
      doc = parse(semantic_xml("== #{word} 400 - Title\n\nText",
                               ":docnumber: 4\n:partnumber: B\n" \
                               ":language: #{language}"))
      expect(headings(doc).values).to eq([["400", "Title"]])
    end
  end

  describe "headings that stay unchanged" do
    let(:body) do
      <<~BODY
        [[S400]]
        == Section 400 - Hydrography

        [[B-401]]
        === B-401 Levels of Detail

        Text
      BODY
    end

    let(:unchanged) do
      { "S400" => [nil, "Section 400 — Hydrography"],
        "B-401" => [nil, "B-401 Levels of Detail"] }
    end

    it "ignores a document that is not a Part" do
      doc = parse(semantic_xml(body, ":docnumber: 4"))
      expect(headings(doc)).to eq(unchanged)
    end

    it "ignores a publication that is not S-4" do
      doc = parse(semantic_xml(body, ":docnumber: 44\n:partnumber: B"))
      expect(headings(doc)).to eq(unchanged)
    end

    {
      "a section title with only a number" =>
        ["== Section 400", [nil, "Section 400"]],
      "a number of another part" =>
        ["=== A-401 Title", [nil, "A-401 Title"]],
      "a number that pubid rejects" =>
        ["=== B-402.1d Title", [nil, "B-402.1d Title"]],
      "a clause with an explicit number" =>
        ["[number=7]\n=== B-403 Title", ["7", "B-403 Title"]],
      "a clause with an explicit branch number" =>
        ["[branch-number=7.2]\n=== B-404 Title", [nil, "B-404 Title"]],
      "an unnumbered clause" =>
        ["[%unnumbered]\n=== B-405 Title", [nil, "B-405 Title"]],
    }.each do |description, (source, expected)|
      it "ignores #{description}" do
        doc = parse(semantic_xml("== Section 400\n\n#{source}\n\nText"))
        expect(headings(doc).values.last).to eq(expected)
      end
    end
  end
end
