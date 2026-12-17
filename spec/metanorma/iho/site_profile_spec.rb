# frozen_string_literal: true

require "spec_helper"
require "yaml"

RSpec.describe Metanorma::Iho::SiteProfile do
  subject(:profile) { described_class.load }

  let(:raw) { YAML.safe_load_file(profile.source_path, aliases: false) }

  it "loads the flavor's data-only profile from the theme home" do
    expect(profile.source_path)
      .to eq(described_class.default_path)
    expect(profile.schema_version).to eq("1")
    expect(profile.id).to eq("iho")
    expect(profile.outputs).to include("site-spa", "site-static")
    expect(profile.language).to eq("en")
    expect(profile.locales).to include("en", "fr", "es")
  end

  it "carries the profile names the collection view configuration uses" do
    site = profile.profile("site-web")
    pdf = profile.profile("print-pdf")
    expect(site.kind).to eq("site")
    expect(site.version).to eq("1")
    expect(site.theme).to eq("iho")
    expect(pdf.kind).to eq("pdf")
    expect(pdf.version).to eq("1")
  end

  it "resolves every theme and profile reference inside the gem" do
    root = described_class.gem_root
    references = [
      profile.theme.profile,
      profile.theme.label_style,
      profile.profile("print-pdf").stylesheet,
    ]
    references.each do |reference|
      resolved = profile.resolve_reference(reference)
      expect(resolved).not_to be_nil
      expect(File.file?(resolved)).to be(true),
                                      "missing profile file #{reference}"
      expect(resolved.start_with?("#{root}/")).to be(true)
    end
  end

  it "maps view kinds to label keys present in every locale table" do
    keys = %w[publication edition part section clause annex appendix
              update-record]
    keys.each do |kind|
      label_key = profile.label_key(kind)
      profile.locales.each do |locale|
        labels = Metanorma::Iho::LocaleLabels.view_labels(locale)
        expect(labels).to have_key(label_key),
                          "no #{label_key} label in locale #{locale}"
      end
    end
    expect(profile.label_key("update-record")).to eq("record_of_updates")
  end

  it "carries title rules for the leaf, part, edition and RoU views" do
    %w[edition part section annex appendix update-record].each do |kind|
      rule = profile.title_rule(kind)
      expect(rule).not_to be_nil, "no title rule for #{kind}"
      expect(rule.template).to include("{label}")
    end
  end

  it "declares authored numbering, shared anchors and locale links" do
    expect(profile.numbering.source).to eq("authored")
    expect(profile.numbering.metadata_keys)
      .to include("number", "anchor", "partnumber", "sequence")
    expect(profile.numbering.structural_fallback).to be(false)
    expect(profile.anchors.metadata_key).to eq("anchor")
    expect(profile.anchors.shared_across_variants).to be(true)
    expect(profile.links.locale_variant).to be(true)
  end

  it "carries no navigation, ordering or split lists" do
    expect(raw.keys).not_to include("navigation", "nav", "sectionsplit",
                                    "outputs_order")
    expect(raw.to_s.downcase).not_to include("sectionsplit")
    expect(raw.to_s).not_to match(/\b[0-9a-f]{7,40}\b/)
  end

  it "round-trips through its lutaml mapping" do
    parsed = described_class.from_yaml(profile.to_yaml)
    expect(parsed.id).to eq(profile.id)
    expect(parsed.titles.map(&:template))
      .to eq(profile.titles.map(&:template))
    expect(parsed.profiles.map(&:name))
      .to eq(profile.profiles.map(&:name))
    expect(parsed.labels.kinds).to eq(profile.labels.kinds)
  end
end
