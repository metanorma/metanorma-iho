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
      [[:doc, "doc"], [:html, "html"], [:pdf, "pdf"], [:presentation, "presentation.xml"], [:rxl, "rxl"], [:xml, "xml"]]
    OUTPUT
    expect(processor.output_formats.sort.to_s).to eq output.strip
  end

  it "registers version against metanorma" do
    expect(processor.version.to_s).to match(%r{^Metanorma::Iho })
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
