# frozen_string_literal: true

require "spec_helper"
require "kaleidl"
require "metanorma/iho/html"

# The label style is the document's, not an output engine's: an S-4 Part
# document (`:docnumber: 4` with `:partnumber:`) carries its own section
# and specification numbers (metanorma-iho#657) and numbers through the
# S-4 label style; every other IHO document follows the IHO label style.
# The flavor table declares the resolver with the flavor; every output
# asks the table for the document's profile.
RSpec.describe Metanorma::Iho::LabelStyle do
  def compile(attrs, body)
    Metanorma::Registry.instance.register(Metanorma::Iho::Processor)
    header = [
      "= Regulations of the IHO for International (INT) Charts",
      ":docfile: test.adoc",
      ":nodoc:",
      ":novalid:",
      ":series: S",
      ":docnumber: 4",
      ":doctype: specification",
      ":edition: 4.10.0",
      ":language: en",
      ":published-date: 2026-03-01",
      ":copyright-year: 2026",
      ":status: in-force",
      ":committee: hssc",
      ":workgroup: ncwg",
      ":mn-document-class: iho",
      *attrs.map { |key, value| ":#{key}: #{value}" },
    ]
    Asciidoctor.convert([header.join("\n"), "", body].join("\n"),
                        backend: :iho, header_footer: true)
  end

  def document(attrs)
    Metanorma::Iho::Document::Root.from_xml(compile(attrs, body))
  end

  let(:body) do
    <<~BODY
      == Section 200 - Chart Framework

      [[A-201]]
      === A-201 Ellipsoid of Reference

      [[A-201.1]]
      ==== A-201.1 Levels of Detail

      [[A-202]]
      === A-202 Projections
    BODY
  end
  let(:s4_document) { document("partnumber" => "A") }
  let(:plain_document) { document({}) }

  describe "selecting the profile by the document" do
    it "selects the S-4 label style for an S-4 Part document" do
      expect(described_class.style_for(s4_document))
        .to eq(described_class::S4_STYLE)
      expect(Metanorma::Core::Flavors.find(:iho).label_style_for(s4_document))
        .to eq(described_class::S4_STYLE)
    end

    it "keeps the IHO label style for every other IHO document" do
      expect(described_class.style_for(plain_document))
        .to eq(described_class::IHO)
      expect(described_class.style_for(nil)).to eq(described_class::IHO)
    end
  end

  describe "the S-4 label style" do
    # The IHO vocabulary: a clause is a Section.
    let(:labels) do
      { "clause" => "Section", "subclause" => "Clause", "table" => "Table" }
    end

    def node(id, type, number: nil, context: nil, children: [])
      { "id" => id, "type" => type, "children" => children,
        "context" => context, "number" => number }.compact
    end

    # Section 200 holding specification A-201, its sub-clause A-201.1,
    # a table under the sub-clause and a figure directly under the
    # Section (the inherited IHO asset numbering).
    let(:tree) do
      figure = node("f1", "figure")
      table = node("t1", "table")
      subclause = node("a2011", "subclause", number: "A-201.1",
                                        context: "SubclauseContext",
                                        children: [table])
      spec = node("a201", "subclause", number: "A-201",
                                    context: "SubclauseContext",
                                    children: [subclause])
      section = node("s200", "clause", number: "200",
                                      context: "ClauseContext",
                                      children: [spec, figure])
      node("doc", "document", context: "DocumentContext", children: [section])
    end

    def labels_for(profile)
      Kaleidl::Engine.new(profile.to_h, labels).label(tree).labels_by_element_id
    end

    def s4_profile
      Metanorma::Html::LabelProfile.load(described_class::S4_STYLE)
    end

    it "extends the IHO label style with the S-4 style name" do
      styles = s4_profile.to_h["instances"]
        .select { |i| i["type"] == "LabelStyle" }
      expect(styles.map { |style| style["properties"]["name"] })
        .to eq(["S-4 Label Style"])
      expect(s4_profile.to_h["instances"]
        .find { |i| i["name"] == "SubclauseLabeller" }
        .dig("properties", "template", "ref")).to eq("SubclauseLabelTemplate")
    end

    it "prints the Section, its specifications and their assets as S-4 does" do
      printed = labels_for(s4_profile)
      expect(printed["s200"].value).to eq("Section 200")
      expect(printed["s200"].reference).to eq("Section 200")
      expect(printed["a201"].value).to eq("A-201")
      expect(printed["a201"].reference).to eq("A-201")
      expect(printed["a2011"].value).to eq("A-201.1")
      expect(printed["t1"].value).to eq("Table 200-1")
      expect(printed["f1"].value).to eq("Figure 200-1")
    end

    # The IHO label style derives a subclause number from its parent's;
    # an S-4 specification number is complete as written.
    it "differs from the IHO label style in the specification numbers alone" do
      printed = labels_for(Kaleidl.load_profile(described_class::IHO))
      expect(printed["s200"].value).to eq("Section 200")
      expect(printed["a201"].value).to eq("200.A-201")
      expect(printed["a2011"].value).to eq("200.A-201.A-201.1")
      expect(printed["t1"].value).to eq("Table 200-1")
      expect(printed["f1"].value).to eq("Figure 200-1")
    end
  end
end
