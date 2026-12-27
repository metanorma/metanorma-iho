# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Metanorma::Iho flavor profile data" do
  let(:data_dir) { File.expand_path("../../../data/iho", __dir__) }
  let(:resolver) { Metanorma::Document::Collection::ProfileResolver.new }
  let(:reference) do
    Metanorma::Document::Collection::ProfileReference.new(
      name: "site-web", kind: "site", version: "1",
      source: "flavor", options: { "flavor" => "iho" }
    )
  end

  before do
    resolver_class = Metanorma::Document::Collection::ProfileResolver
    unless resolver_class.const_defined?(:FLAVOR_SOURCE)
      skip "flavor profile resolution unavailable"
    end
  end

  it "ships the IHO site, theme and pdf profiles as the flavor profile data package" do
    expect(File.file?(File.join(data_dir, "site.yaml"))).to be true
    expect(File.file?(File.join(data_dir, "theme.yaml"))).to be true
    expect(File.file?(File.join(data_dir, "assets", "iho-logo.svg"))).to be true
    expect(File.file?(File.join(data_dir, "pdf.xsl"))).to be true
  end

  it "resolves the iho flavor by name to the site and theme profiles" do
    resolution = resolver.resolve(reference)

    expect(resolution.valid?).to be true
    expect(resolution.site_profile).not_to be_nil
    expect(resolution.theme_profile).not_to be_nil
    expect(resolution.site_profile.id).to eq("iho")
    expect(resolution.site_profile.brand.name).to eq("IHO")
    expect(resolution.site_profile.brand.logo.file).to eq("assets/iho-logo.svg")
    expect(resolution.site_profile.palette.primary).to eq("#05164D")
    expect(resolution.site_profile.palette.accent).to eq("#00AAA9")
    expect(resolution.theme_profile.primary).to eq("#05164D")
    expect(resolution.theme_profile.accent).to eq("#00AAA9")
    expect(resolution.theme_profile.font_body).to include("Source Serif 4")
    expect(resolution.theme_profile.source_dir).to eq(data_dir)
  end

  it "resolves the iho flavor pdf profile to the publication stylesheet" do
    reference = Metanorma::Document::Collection::ProfileReference.new(
      name: "print-pdf", kind: "pdf", version: "1",
      source: "flavor", options: { "flavor" => "iho" }
    )
    resolution = resolver.resolve(reference)

    expect(resolution.valid?).to be true
    expect(resolution.pdf_profile).not_to be_nil
    expect(resolution.pdf_profile.path).to eq(File.join(data_dir, "pdf.xsl"))
  end

  it "carries the IHO logo assets the theme references" do
    resolution = resolver.resolve(reference)
    files = resolution.theme_profile.logos.map(&:file)

    expect(files).not_to be_empty
    files.each do |file|
      expect(File.file?(File.join(data_dir, "assets", file))).to be true
    end
  end
end
