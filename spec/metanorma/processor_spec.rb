require "spec_helper"
require "metanorma-core"
require "tmpdir"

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
      [[:doc, "docx"], [:docx, "docx"], [:html, "html"], [:pdf, "pdf"], [:presentation, "presentation.xml"], [:rxl, "rxl"], [:xml, "xml"]]
    OUTPUT
    expect(processor.output_formats.sort.to_s).to eq output.strip
  end

  it "registers version against metanorma" do
    expect(processor.version.to_s).to match(%r{^Metanorma::Iho })
  end

  context "Word output" do
    %i[doc docx].each do |format|
      it "writes :#{format} as DOCX, from presentation XML" do
        expect(processor.use_presentation_xml(format)).to be true
        Dir.mktmpdir do |dir|
          inname = File.join(dir, "in.presentation.xml")
          input = "#{ASCIIDOC_BLANK_HDR}\n== Scope\n\nSome text.\n"
          xml = Metanorma::Iho::Presentation::XMLConvert.new({})
            .convert("in", processor.input_to_isodoc(input, nil), true)
          File.write(inname, xml)
          out = File.join(dir, "out.#{processor.output_formats[format]}")
          processor.output(nil, inname, out, format)
          expect(File.binread(out, 2)).to eq "PK"
        end
      end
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
