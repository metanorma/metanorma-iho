require "spec_helper"
require "metanorma-core"
require "fileutils"

RSpec.describe Metanorma::Iho::Processor do
  registry = Metanorma::Registry.instance
  registry.register(Metanorma::Iho::Processor)

  let(:processor) do
    registry.find_processor(:iho)
  end

  it "registers against metanorma" do
    expect(processor).not_to be nil
  end

  it "registers output formats against metanorma" do
    output = <<~OUTPUT
      [[:doc, "doc"], [:docx, "docx"], [:html, "html"], [:pdf, "pdf"], [:presentation, "presentation.xml"], [:rxl, "rxl"], [:xml, "xml"]]
    OUTPUT
    expect(processor.output_formats.sort.to_s).to eq output.strip
  end

  it "registers version against metanorma" do
    expect(processor.version.to_s).to match(%r{^Metanorma::Iho })
  end

  context "Word output" do
    let(:dir) { Dir.mktmpdir("iho-docx") }
    let(:inname) { File.join(dir, "in.presentation.xml") }

    before do
      input = <<~INPUT
        #{ASCIIDOC_BLANK_HDR}

        == Scope

        Some text.
      INPUT
      xml = processor.input_to_isodoc(input, nil)
      File.write(inname, xml)
      allow(IsoDoc::Iho::WordConvert).to receive(:new).and_call_original
    end

    after { FileUtils.rm_rf(dir) }

    it "writes a DOCX zip for :docx without the legacy WordConvert" do
      out = File.join(dir, "out.docx")
      processor.output(nil, inname, out, :docx)
      expect(File.binread(out, 2)).to eq "PK"
      expect(IsoDoc::Iho::WordConvert).not_to have_received(:new)
    end

    it "keeps :doc on the legacy converter, not a DOCX zip" do
      out = File.join(dir, "out.doc")
      processor.output(nil, inname, out, :doc)
      expect(IsoDoc::Iho::WordConvert).to have_received(:new).at_least(:once)
      expect(File.binread(out, 2)).not_to eq "PK"
    end
  end

  it "generates IsoDoc XML from a blank document" do
    input = <<~"INPUT"
      #{ASCIIDOC_BLANK_HDR}
    INPUT

    output = strip_guid(<<~"OUTPUT")
          #{BLANK_HDR}
      <sections/>
      </metanorma>
    OUTPUT

    expect(strip_guid(processor
      .input_to_isodoc(input, nil)))
      .to be_xml_equivalent_to output
  end

end
