# frozen_string_literal: true

require "spec_helper"
require "yaml"

# mxg #21/#34/#58: the IHO flavor package data (data/iho) is what the Ruby
# shims read — label-style selection and profiles, i18n tables, normative
# boilerplate, theme, presentation profile, publisher marks and branding.
# The legacy lib/ files stay as the migration fallback.
RSpec.describe "IHO flavor package data" do
  let(:package_dir) { File.expand_path("../../data/iho", __dir__) }
  let(:manifest) do
    YAML.safe_load(File.read(File.join(package_dir, "flavor.yaml"),
                             encoding: "UTF-8"), aliases: false)
  end

  it "declares publisher branding with the logo asset in the package" do
    branding = manifest.fetch("branding")

    expect(branding["name"])
      .to eq("International Hydrographic Organization")
    expect(branding["abbreviation"]).to eq("IHO")
    expect(branding["logo"]).to eq("outputs/theme/assets/iho-logo.svg")
    expect(File.file?(File.join(package_dir, branding["logo"]))).to be(true)
  end

  it "selects the label-style profiles and selection rule from the package" do
    style = Metanorma::Iho::LabelStyle

    expect(style::IHO)
      .to eq(File.join(package_dir, "ladl", "label_style.lml"))
    expect(style::S4)
      .to eq(File.join(package_dir, "ladl", "s4_label_style.lml"))
    expect(style::SELECTION_PATH)
      .to eq(File.join(package_dir, "ladl", "selection.yaml"))
    expect(style::SELECTION).to include(
      "default" => "iho",
      "rules" => [{
        "style" => "s4",
        "match" => { "docnumber" => "4", "identifier_part" => true },
      }]
    )
  end

  it "reads the i18n locale tables from the package" do
    config = Metanorma::Iho.configuration

    expect(config.i18nyaml).to eq(
      "en" => File.join(package_dir, "i18n", "i18n-en.yaml"),
      "fr" => File.join(package_dir, "i18n", "i18n-fr.yaml"),
      "es" => File.join(package_dir, "i18n", "i18n-es.yaml")
    )
    expect(Metanorma::Iho::LocaleLabels::I18N_DIR)
      .to eq(File.join(package_dir, "i18n"))
    expect(Metanorma::Iho::LocaleLabels.labels("fr")["table_of_contents"])
      .to eq("Table des matières")
  end

  it "reads the normative boilerplate from the package" do
    config = Metanorma::Iho.configuration

    expect(config.boilerplate).to eq(
      "en" => File.join(package_dir, "boilerplate", "boilerplate.adoc"),
      "fr" => File.join(package_dir, "boilerplate", "boilerplate-fr.adoc"),
      "es" => File.join(package_dir, "boilerplate", "boilerplate-es.adoc")
    )
    expect(File.read(config.boilerplate["fr"]))
      .to include("Organisation hydrographique internationale")
  end

  it "loads the HTML theme and publisher marks from the package" do
    theme_dir = Metanorma::Iho::Html::THEME_DIR
    theme = Metanorma::Html::Theme.from_theme_dir(theme_dir)

    expect(theme_dir).to eq(File.join(package_dir, "outputs", "theme"))
    expect(theme.publisher_name).to eq("IHO")
    expect(theme.logo_file(publisher: "IHO", use: "cover",
                           style: "color-light", lang: "fr"))
      .to eq("iho-logo_iho-fr.svg")
    asset = theme.resolve_logo_asset("iho-logo_iho-fr.svg")
    expect(asset)
      .to eq(File.join(theme_dir, "assets", "iho-logo_iho-fr.svg"))
    expect(File.file?(asset)).to be(true)
    expect(theme.resolve_template("index.html.liquid"))
      .to eq(File.join(theme_dir, "templates", "index.html.liquid"))
    expect(Metanorma::Iho::Html::Renderer.new.resolve_theme.theme_dir)
      .to eq(theme_dir)
  end

  it "embeds the publisher marks from the package in presentation XML" do
    expect(Metanorma::Iho::Presentation::LOGO_DIR)
      .to eq(File.join(package_dir, "outputs", "theme", "assets"))
    expect(File.file?(File.join(Metanorma::Iho::Presentation::LOGO_DIR,
                               "iho-logo_iho-tile-sign.svg"))).to be(true)
  end

  it "loads the presentation profile from the package" do
    profile = Metanorma::Iho::SiteProfile.load

    expect(profile.source_path)
      .to eq(File.join(package_dir, "presentation", "site.yaml"))
    expect(Metanorma::Iho::SiteProfile.default_path)
      .to eq(File.join(package_dir, "presentation", "site.yaml"))
    expect(profile.resolve_reference(profile.theme.profile))
      .to eq(File.join(package_dir, "outputs", "theme", "theme.yaml"))
    expect(profile.resolve_reference(profile.theme.label_style))
      .to eq(File.join(package_dir, "ladl", "label_style.lml"))
    expect(profile.resolve_reference(
             profile.profile("print-pdf").stylesheet
           )).to eq(File.join(package_dir, "pdf.xsl"))
  end
end
