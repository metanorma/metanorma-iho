# frozen_string_literal: true

require "spec_helper"
require "metanorma/iho/html"

# The legacy isodoc cover pipeline reads the flavor's publisher marks
# from the canonical theme home (metanorma-iho#616): the presentation
# XML bibdata embeds the language-keyed SVG bodies of
# lib/metanorma/iho/themes/iho/assets/.
RSpec.describe Metanorma::Iho do
  # The legacy isodoc cover pipeline reads the flavor's publisher marks
  # from the canonical theme home (metanorma-iho#616): the presentation
  # XML bibdata embeds the language-keyed SVG bodies of
  # lib/metanorma/iho/themes/iho/assets/.
  let(:theme_assets) do
    File.join(Metanorma::Iho::Html::THEME_DIR, "assets")
  end

  let(:xml) do
    <<~XML
      <metanorma xmlns="https://www.metanorma.org/ns/standoc" type="semantic" flavor="iho">
        <bibdata type="standard">
          <title language="#{lang}" type="main">Test document</title>
          <docidentifier>S-411</docidentifier>
          <docnumber>411</docnumber>
          <language>#{lang}</language>
          <script>Latn</script>
          <contributor>
            <role type="publisher"/>
            <organization>
              <name>International Hydrographic Organization</name>
              <abbreviation>IHO</abbreviation>
            </organization>
          </contributor>
        </bibdata>
        <sections>
          <clause id="c1"><title>Scope</title>
            <p id="p1">Test text.</p>
          </clause>
        </sections>
      </metanorma>
    XML
  end

  def pres_xml
    Metanorma::Iho::Presentation::XMLConvert.new({})
      .convert("test", xml, true)
  end

  # A stable per-file token: each mark carries a unique uuid id on its
  # root svg element.
  def svg_uuid(file)
    File.read(File.join(theme_assets, file))
      .slice(/id="uuid-[0-9a-f-]+"/)
  end

  TILE_STEMS = %w[iho-logo_iho-tile-desc iho-logo_iho-tile-mark].freeze

  %w[en fr es].each do |language|
    context "with a #{language} document" do
      let(:lang) { language }

      it "embeds the cover, tile-desc and tile-mark marks of the theme home" do
        output = pres_xml
        aggregate_failures do
          TILE_STEMS.each do |stem|
            expect(output).to include(svg_uuid("#{stem}-#{language}.svg"))
          end
        end
      end

      it "embeds the language-neutral tile-sign mark" do
        expect(pres_xml).to include(svg_uuid("iho-logo_iho-tile-sign.svg"))
      end
    end
  end

  context "with an unsupported document language" do
    let(:lang) { "de" }

    it "falls back to the English marks" do
      output = pres_xml
      expect(output).to include(svg_uuid("iho-logo_iho-tile-desc-en.svg"))
      expect(output).to include(svg_uuid("iho-logo_iho-tile-mark-en.svg"))
    end
  end

  it "resolves Metanorma::Iho::Presentation::LOGO_DIR to the theme home assets" do
    expect(Metanorma::Iho::Presentation::LOGO_DIR).to eq(theme_assets)
    expect(File.directory?(Metanorma::Iho::Presentation::LOGO_DIR)).to be(true)
  end
end
