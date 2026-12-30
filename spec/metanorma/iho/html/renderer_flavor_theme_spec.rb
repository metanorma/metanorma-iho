# frozen_string_literal: true

require "spec_helper"
require "metanorma/iho/html"
require_relative "../../../support/shared_examples/theme_logo_contract"

# The flavor theme home: the iho theme lives in the flavor package at
# data/iho/outputs/theme/ (mxg #34; the legacy lib/metanorma/iho/themes/iho/
# copy is the fallback), carries the publisher marks as logo records, and is
# the theme the renderer loads at render time.
RSpec.describe Metanorma::Iho::Html::Renderer do
  let(:package_theme_dir) do
    File.expand_path("../../../../data/iho/outputs/theme", __dir__)
  end
  let(:theme_dir) { Metanorma::Iho::Html::THEME_DIR }
  let(:theme) { Metanorma::Html::Theme.from_theme_dir(theme_dir) }

  it "points THEME_DIR at the flavor package theme bundle" do
    expect(theme_dir).to eq(package_theme_dir)
  end

  it "carries the theme.yaml of the full theme dir" do
    expect(File.file?(File.join(theme_dir, "theme.yaml"))).to be(true)
  end

  it "carries the assets/ of the full theme dir" do
    expect(File.directory?(File.join(theme_dir, "assets"))).to be(true)
  end

  it "carries the templates/ of the full theme dir" do
    expect(File.directory?(File.join(theme_dir, "templates"))).to be(true)
  end

  it "loads via the harness's theme-dir override path" do
    expect(theme.theme_dir).to eq(theme_dir)
  end

  it "resolves the flavor's assets from the gem dir" do
    expect(theme.resolve_asset("registry.css")).to eq(
      File.join(theme_dir, "assets", "registry.css"),
    )
  end

  it "defaults the renderer to the flavor theme dir" do
    expect(described_class.new.resolve_theme.theme_dir).to eq(theme_dir)
  end

  it "defaults the renderer away from the engine's data/themes copies" do
    engine_dir = File.expand_path(
      File.join(Metanorma::Html::Theme::THEMES_DIR, "iho"),
    )
    expect(described_class.new.resolve_theme.theme_dir).not_to eq(engine_dir)
  end

  it_behaves_like "theme logo contract" do
    let(:theme) { Metanorma::Html::Theme.from_theme_dir(theme_dir) }
  end

  describe "declared language matrix" do
    # Every mark file carries exactly one record; IHO is trilingual and
    # the language token is last in the filename.
    let(:lang_files) do
      {
        "en" => %w[iho-logo_iho-en.svg
                   iho-logo_iho-tile-desc-en.svg
                   iho-logo_iho-tile-mark-en.svg],
        "fr" => %w[iho-logo_iho-fr.svg
                   iho-logo_iho-tile-desc-fr.svg
                   iho-logo_iho-tile-mark-fr.svg],
        "es" => %w[iho-logo_iho-es.svg
                   iho-logo_iho-tile-desc-es.svg
                   iho-logo_iho-tile-mark-es.svg],
      }
    end

    it "declares a cover, tile-desc and tile-mark record " \
       "per official language" do
      aggregate_failures do
        lang_files.each do |lang, files|
          files.each do |file|
            record = theme.logos.find do |r|
              r.lang == lang && r.file == file
            end
            expect(record).not_to be_nil,
                                  "no record for #{file} (lang #{lang})"
            expect(File.file?(File.join(theme_dir, "assets", file)))
              .to be(true), "missing file for #{file} (lang #{lang})"
          end
        end
      end
    end

    it "declares the language-neutral cover and tile-sign marks" do
      %w[iho-logo.svg iho-logo_iho-tile-sign.svg].each do |file|
        record = theme.logos.find { |r| r.lang.nil? && r.file == file }
        expect(record).not_to be_nil, "no record for #{file}"
        expect(File.file?(File.join(theme_dir, "assets", file))).to be(true)
      end
    end

    it "records every mark file on disk exactly once" do
      files = Dir.children(File.join(theme_dir, "assets")).grep(/\.svg\z/)
      expect(files.size).to eq(11)
      expect(theme.logos.map(&:file).tally.select { |_, n| n > 1 })
        .to be_empty
      expect(files - theme.logos.map(&:file)).to be_empty
    end
  end
end
