require "spec_helper"

# metanorma-iho#566: S-4 is published in English, French and Spanish
# editions with identical numbering; the flavour selects its strings and
# boilerplate by document language.
RSpec.describe "IHO French and Spanish i18n" do
  def labels(lang)
    conv = Metanorma::Iho::Presentation::XMLConvert.new({})
    conv.i18n_init(lang, "Latn", nil)
    conv.i18n.get
  end

  def boilerplate(lang)
    input = <<~INPUT
      = Document title
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :language: #{lang}
    INPUT
    xml = Nokogiri::XML(Asciidoctor.convert(input, backend: :iho,
                                                   header_footer: true))
    xml.remove_namespaces!
    xml.at("//boilerplate")
  end

  it "selects the flavour strings by document language" do
    en = labels("en")
    expect(en["clause"]).to eq "Section"
    expect(en["table_of_contents"]).to eq "Contents"
    expect(en["org_name"]).to eq "International Hydrographic Organization"

    fr = labels("fr")
    expect(fr["clause"]).to eq "Section"
    expect(fr["table_of_contents"]).to eq "Table des matières"
    expect(fr["org_name"]).to eq "Organisation hydrographique internationale"
    expect(fr["org_abbrev"]).to eq "OHI"

    es = labels("es")
    expect(es["clause"]).to eq "Sección"
    expect(es["table_of_contents"]).to eq "Contenidos"
    expect(es["org_name"]).to eq "Organización Hidrográfica Internacional"
    expect(es["org_abbrev"]).to eq "OHI"
  end

  it "keeps the English flavour strings for other languages" do
    de = labels("de")
    expect(de["clause"]).to eq "Section"
    expect(de["org_name"]).to eq "International Hydrographic Organization"
  end

  it "selects the boilerplate by document language" do
    expect(boilerplate("en").at("//copyright-statement").text)
      .to include "© Copyright International Hydrographic Organization"
    expect(boilerplate("fr").at("//copyright-statement").text)
      .to include "Organisation hydrographique internationale"
    expect(boilerplate("es").at("//copyright-statement").text)
      .to include "Organización Hidrográfica Internacional"
    expect(boilerplate("es").at("//feedback-statement").text)
      .to include "Principado de Monaco"
  end

  it "keeps the English boilerplate for other languages" do
    expect(boilerplate("de").at("//copyright-statement").text)
      .to include "© Copyright International Hydrographic Organization"
  end
end
