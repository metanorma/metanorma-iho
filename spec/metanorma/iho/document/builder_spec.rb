# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "metanorma/iho/document"

# The IHO document builder over typed Ceradoc CoreModel nodes: the IHO
# bibliographic record, the IHO boilerplate, and the IHO front matter.
RSpec.describe Metanorma::Iho::Document::Builder do
  let(:core) { Ceradoc::CoreModel }
  let(:attributes) do
    {
      "series" => "C",
      "docnumber" => "17",
      "doctype" => "standard",
      "edition" => "2.0.0",
      "published-date" => "2017-01",
      "copyright-year" => "2017",
      "status" => "in-force",
      "committee" => "ircc",
      "workgroup" => "msdiwg",
      "language" => "en",
      "mn-document-class" => "iho",
    }
  end
  let(:node) { Metanorma::Document::Builder::Attributes.new(attributes) }
  let(:converter) do
    Metanorma::Document::Builder::FlavorConverter.for(:iho, node)
  end

  def paragraph(text)
    core::ParagraphBlock.new(children: [core::TextContent.new(text: text)])
  end

  def section(title, children)
    core::SectionElement.new(title: title, level: 1, children: children)
  end

  def build(*children)
    document = core::DocumentElement.new(
      title: "Spatial Data Infrastructures",
      children: children,
    )
    described_class.build(document,
                          root_class: Metanorma::Iho::Document::Root,
                          converter: converter, node: node)
  end

  describe "the IHO bibliographic record" do
    let(:root) { build(section("Scope", [paragraph("The scope.")])) }
    let(:bibdata) { root.bibdata }

    it "builds a Relaton IHO item" do
      expect(bibdata).to be_a(Relaton::Iho::ItemData)
      expect(bibdata.title.first.content)
        .to eq("Spatial Data Infrastructures")
      expect(bibdata.docidentifier.first.type).to eq("IHO")
      expect(bibdata.docidentifier.first.content).to eq("C-17")
      expect(bibdata.docnumber).to eq("17")
    end

    it "states the series, status, dates and contributors" do
      expect(bibdata.series.first.title.first.content).to eq("Capacity Building")
      expect(bibdata.series.first.abbreviation.content).to eq("C")
      expect(bibdata.status.stage.content).to eq("in-force")
      expect(bibdata.date.first.type).to eq("published")
      expect(bibdata.date.first.at.to_s).to eq("2017-01")
      expect(bibdata.copyright.first.from).to eq("2017")
      roles = bibdata.contributor.map { |c| c.role.first.type }
      expect(roles).to include("author", "publisher")
      publisher = bibdata.contributor.find { |c| c.role.first.type == "publisher" }
      expect(publisher.organization.name.first.content)
        .to eq("International Hydrographic Organization")
      expect(publisher.organization.abbreviation.content).to eq("IHO")
    end

    it "carries the IHO extension with the doctype and structured identifier" do
      expect(bibdata.ext.doctype.content).to eq("standard")
      expect(bibdata.ext.flavor).to eq("iho")
      expect(bibdata.ext.structuredidentifier.first.docnumber).to eq("17")
      expect(bibdata.ext.schema_version).to be_nil
    end

    it "names the committee as an author organization with subdivisions" do
      committee = bibdata.contributor.find do |c|
        c.role.first.description&.first&.content == "committee"
      end
      expect(committee.role.first.type).to eq("author")
      org = committee.organization
      expect(org.name.first.content)
        .to eq("International Hydrographic Organization")
      expect(org.abbreviation).to be_nil
      expect(org.subdivision.map(&:type)).to eq(%w[Committee Workgroup])
      expect(org.subdivision.map { |s| s.name.first.content })
        .to eq(%w[ircc msdiwg])
    end
  end

  describe "the document preamble" do
    let(:root) do
      build(
        paragraph("The 17th International Hydrographic Conference directed that."),
        section("Introduction", [paragraph("The purpose of this document.")]),
        section("Scope", [paragraph("The scope.")]),
      )
    end

    it "builds the preamble as the foreword of the preface" do
      foreword = root.preface.foreword
      expect(foreword).to be_a(Metanorma::Standoc::Document::Sections::Foreword)
      expect(foreword.obligation).to eq("informative")
      expect(foreword.title.text.join).to eq("Foreword")
      expect(foreword.paragraphs.first.text.join)
        .to eq("The 17th International Hydrographic Conference directed that.")
    end

    it "places an Introduction section in the preface" do
      introduction = root.preface.introduction
      expect(introduction)
        .to be_a(Metanorma::Standoc::Document::Sections::Introduction)
      expect(introduction.obligation).to eq("informative")
      expect(introduction.title.text.join).to eq("Introduction")
      expect(introduction.paragraphs.first.text.join)
        .to eq("The purpose of this document.")
    end

    it "leaves the body sections under <sections>" do
      expect(root.sections.clause.map { |c| c.title.text.join })
        .to eq(["Scope"])
    end

    it "keeps the body sections when the document opens with its title" do
      root = build(
        core::HeaderElement.new(level: 0, title: "Spatial Data Infrastructures"),
        section("Scope", [paragraph("The scope.")]),
      )
      expect(root.sections.clause.map { |c| c.title.text.join })
        .to eq(["Scope"])
    end

    it "keeps the preamble when the bibliography is hoisted ahead of it" do
      root = build(
        core::Bibliography.new(id: "references", title: "References",
                               entries: []),
        core::HeaderElement.new(level: 0, title: "Spatial Data Infrastructures"),
        paragraph("Preamble paragraph."),
        section("Scope", [paragraph("The scope.")]),
      )
      expect(root.preface.foreword.paragraphs.first.text.join)
        .to eq("Preamble paragraph.")
      expect(root.sections.clause.map { |c| c.title.text.join })
        .to eq(["Scope"])
      expect(root.sections.references.map(&:normative)).to eq([true])
    end

    it "builds an appendix section as an annex with its subclauses" do
      annex = core::SectionElement.new(
        title: "SDI Best Practice", level: 1,
        attributes: core::Metadata.new(entries: [
          core::MetadataEntry.new(key: "style", value: "appendix"),
        ]),
        children: [
          core::SectionElement.new(
            title: "Background", level: 2,
            children: [paragraph("Annex background.")],
          ),
        ],
      )
      root = build(annex, section("Scope", [paragraph("The scope.")]))
      expect(root.sections.clause.map { |c| c.title.text.join })
        .to eq(["Scope"])
      expect(root.annex.size).to eq(1)
      expect(root.annex.first.title.text.join).to eq("SDI Best Practice")
      expect(root.annex.first.clause.first.title.text.join)
        .to eq("Background")
    end
  end

  describe "the boilerplate" do
    let(:root) { build(section("Scope", [paragraph("The scope.")])) }

    it "builds the IHO copyright, license and feedback statements" do
      boilerplate = root.boilerplate
      expect(boilerplate).to be_a(Metanorma::Standoc::Document::Boilerplate)
      expect(boilerplate.copyright_statement).not_to be_empty
      expect(boilerplate.license_statement).not_to be_empty
      expect(boilerplate.feedback_statement).not_to be_empty
      xml = boilerplate.to_xml
      expect(xml).to include("© Copyright International Hydrographic Organization 2017")
      expect(xml).to include("International Hydrographic Organization")
    end

    it "merges the statements of a boilerplate-authority file" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "authority.adoc")
        File.write(path, <<~ADOC)
          == copyright-statement
          === {blank}
          Custom copyright statement.

          == legal-statement
          === {blank}
          Custom legal statement.
        ADOC
        attributes["boilerplate-authority"] = path
        boilerplate = root.boilerplate
        xml = boilerplate.to_xml
        expect(xml).to include("Custom copyright statement.")
        expect(xml).to include("Custom legal statement.")
        expect(xml).not_to include("© Copyright International Hydrographic Organization")
        expect(xml).to include("The IHO Logo or other identifiers")
      end
    end
  end
end
