require "spec_helper"

RSpec.describe "dump remaining goldens" do
  it "dumps section html stage and xref widgets1 clause" do
    dedent = lambda do |text|
      lines = text.lines
      min = lines.reject { |l| l.strip.empty? }
                 .map { |l| l[/\A */].size }.min || 0
      lines.map { |l| l.strip.empty? ? l : l[min..] }.join
    end

    sec = File.readlines("spec/isodoc/section_spec.rb")
    sec_input = dedent.call(sec[784...830].join)

    xrf = File.readlines("spec/isodoc/xref_spec.rb")
    xrf_input = dedent.call(xrf[1343...1428].join)

    pres_output = IsoDoc::Iho::PresentationXMLConvert
                  .new(presxml_options).convert("test", sec_input, true)
    html = strip_guid(IsoDoc::Iho::HtmlConvert.new({})
      .convert("test", pres_output, true)
      .gsub(%r{^.*<body}m, "<body")
      .gsub(%r{</body>.*}m, "</body>"))
    lines = html.lines
    main_idx = lines.index { |l| l.strip == '<div class="main-section">' }
    File.write("/tmp/iho-html-tail.xml", lines[(main_idx + 1)..].join)

    pres2 = IsoDoc::Iho::PresentationXMLConvert
            .new(presxml_options).convert("test", xrf_input, true)
    frag = strip_guid(Nokogiri.XML(pres2)
      .at("//xmlns:clause[@id='widgets1']").to_xml)
    File.write("/tmp/iho-widgets1.xml", frag)
  end
end
