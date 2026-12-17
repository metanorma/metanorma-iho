# frozen_string_literal: true

require "spec_helper"

RSpec.describe Metanorma::Iho::CitationStyle do
  # A reference whose own language differs from the document's (OIML
  # records carry ISO 639-2 codes like "eng"): the per-language renderer
  # General#renderer_for builds must carry this flavor's style, not the
  # engine default author-date style
  it "renders a reference in another language with the flavor style" do
    en = <<~INPUT
      <bibitem type="standard">
        <title>International vocabulary of terms in legal metrology</title>
        <docidentifier type="OIML" primary="true">OIML V 1</docidentifier>
        <language>en</language>
        <relation type="instanceOf">
          <bibitem type="standard">
            <title>International vocabulary of terms in legal metrology</title>
            <docidentifier type="OIML" primary="true">OIML V 1:2022</docidentifier>
          </bibitem>
        </relation>
      </bibitem>
    INPUT
    eng = en.sub("<language>en</language>", "<language>eng</language>")
    p = described_class.new("language" => "en", "script" => "Latn")
    expect(p.render(eng)).to eq(p.render(en))
  end
end
