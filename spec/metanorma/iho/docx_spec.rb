# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "zip"

RSpec.describe Metanorma::Iho::Docx::Converter do
  # Any bytes do: the adapter embeds the metafile without reading it.
  def emf_logo(type)
    <<~XML
      <logo type="#{type}"><image mimetype="image/svg+xml">
        <svg xmlns="http://www.w3.org/2000/svg"/>
        <emf src="data:application/x-msmetafile;base64,#{[type].pack('m0')}"/>
      </image></logo>
    XML
  end

  def clause(id, title, body = "<p>Text of #{title}.</p>", tag: "clause")
    "<#{tag} id='#{id}'><title>#{title}</title>" \
      "<fmt-title depth='1'>#{title}</fmt-title>#{body}</#{tag}>"
  end

  def presentation(publisher: "International Hydrographic Organization",
                   sections: clause("scope", "Scope"), annexes: "",
                   introduction: "", toc_levels: 2)
    <<~XML
      <metanorma xmlns="https://www.metanorma.org/ns/standoc" type="presentation" flavor="iho">
        <bibdata type="standard">
          <title type="main" language="en">Standards of Competence</title>
          <docnumber>5A</docnumber>
          <docidentifier type="IHO" primary="true">S-5A</docidentifier>
          <contributor><role type="publisher"/><organization>
            <name>#{publisher}</name>
            #{%w[full mark sign desc].map { |t| emf_logo(t) }.join}
          </organization></contributor>
          <edition>1.0.2</edition>
          <language>en</language>
          <script>Latn</script>
          <status><stage>in-force</stage></status>
          <copyright><from>2018</from></copyright>
          <ext><doctype>standard</doctype></ext>
        </bibdata>
        <metanorma-extension><presentation-metadata>
          <doc-toc-heading-levels>#{toc_levels}</doc-toc-heading-levels>
        </presentation-metadata></metanorma-extension>
        <boilerplate>
          <copyright-statement><clause><p>Copyright notice.</p></clause></copyright-statement>
          <license-statement><clause><p>Licence terms.</p>
            <quote><p>Quoted permission.</p></quote><p>Logo terms.</p>
          </clause></license-statement>
          <feedback-statement><p>Published by the<br/> Secretariat</p></feedback-statement>
        </boilerplate>
        <preface>
          <clause type="toc" id="toc"><fmt-title depth="1">Contents</fmt-title></clause>
          #{clause('fwd', 'Foreword', tag: 'foreword')}
          #{introduction}
          #{clause('doccontrol', 'Document control')}
        </preface>
        <sections>#{sections}</sections>
        #{annexes}
      </metanorma>
    XML
  end

  def render(xml, output: "out.docx", &block)
    Dir.mktmpdir do |dir|
      described_class.new({}).convert("in.presentation.xml", xml, false,
                                      File.join(dir, output))
      Zip::File.open(File.join(dir, "out.docx"), &block)
    end
  end

  def part(zip, name)
    Nokogiri::XML(zip.find_entry(name).get_input_stream(&:read), &:strict)
  end

  def text(node)
    node.xpath(".//w:t | .//w:tab | .//w:ptab | .//w:instrText").map do |n|
      %w[tab ptab].include?(n.name) ? "|" : n.text
    end.join.gsub(/[[:space:]]+/, " ").strip
  end

  # One entry per section: its body blocks and its sectPr.
  def sections(zip)
    blocks = part(zip, "word/document.xml").xpath("//w:body/*")
    blocks.slice_after { |b| b.at_xpath("w:pPr/w:sectPr") }.map do |group|
      [group, group.last.at_xpath("descendant-or-self::w:sectPr")]
    end
  end

  # Header or footer text of a section, by reference type.
  def furniture(zip, sect_pr, kind, type)
    ref = sect_pr.at_xpath("w:#{kind}Reference[@w:type='#{type}']")
    ref or return
    rels = part(zip, "word/_rels/document.xml.rels")
    target = rels.at_xpath("//*[@Id='#{ref['r:id']}']")["Target"]
    text(part(zip, "word/#{target}"))
  end

  def styled(zip, style)
    part(zip, "word/document.xml")
      .xpath("//w:p[w:pPr/w:pStyle[@w:val='#{style}']]").map { |p| text(p) }
  end

  it "builds the cover from the publisher logos and the feedback statement" do
    render(presentation) do |zip|
      cover, = sections(zip).first
      cover_text = cover.map { |b| text(b) }.join(" ")
      expect(cover_text).to include("S-5A Edition 1.0.2",
                                    "Standards of Competence",
                                    "Published by the", "Secretariat")
      expect(cover_text).not_to include("Copyright notice.")
      drawings = cover.sum { |b| b.xpath(".//w:drawing").size }
      expect(drawings).to eq(3)
      types = zip.find_entry("[Content_Types].xml").get_input_stream(&:read)
      expect(types).to include('Extension="emf" ContentType="image/x-emf"')
    end
  end

  it "keeps the running header, footer and page numbering of each section" do
    render(presentation) do |zip|
      cover, front, body = sections(zip).map(&:last)
      settings = part(zip, "word/settings.xml")
      expect(settings.at_xpath("//w:evenAndOddHeaders")).not_to be_nil
      expect(cover.xpath("w:headerReference|w:footerReference")).to be_empty
      owner = "© International Hydrographic Organization 2018 – " \
              "All rights reserved"
      [front, body].each do |sect_pr|
        expect(furniture(zip, sect_pr, "header", "default")).to eq("S-5A")
        expect(furniture(zip, sect_pr, "header", "even")).to eq("S-5A")
        expect(furniture(zip, sect_pr, "footer", "default"))
          .to eq("#{owner}| PAGE")
        expect(furniture(zip, sect_pr, "footer", "even"))
          .to eq("PAGE |#{owner}")
      end
      expect(front.at_xpath("w:pgNumType/@w:fmt").text).to eq("lowerRoman")
      expect(front.at_xpath("w:pgNumType/@w:start")).to be_nil
      expect(body.at_xpath("w:pgNumType/@w:start").text).to eq("1")
    end
  end

  it "names the publisher of the document in the footer" do
    xml = presentation(publisher: "World Meteorological Organization")
    render(xml) do |zip|
      body = sections(zip).last.last
      expect(furniture(zip, body, "footer", "default"))
        .to include("© World Meteorological Organization 2018")
    end
  end

  it "boxes the copyright and licence statements, quotes included, " \
     "ahead of the contents and preface headings" do
    render(presentation) do |zip|
      box = part(zip, "word/document.xml").xpath("//w:body/w:tbl").last
      expect(box.xpath(".//w:p").map { |p| text(p) }).to eq(
        ["Copyright notice.", "Licence terms.", "Quoted permission.",
         "Logo terms."],
      )
      expect(styled(zip, "zzContents")).to eq(["Contents"])
      expect(styled(zip, "ForewordTitle")).to eq(["Foreword"])
      expect(styled(zip, "Heading1")).to eq(["Document control", "Scope"])
    end
  end

  it "lists the contents down to the document's heading level" do
    sub = clause("sub", "Deeper")
    sections = clause("scope", "Scope",
                      clause("mid", "Middle", sub))
    introduction = clause("intro", "Introduction", clause("aim", "Purpose"),
                          tag: "introduction")
    xml = presentation(sections: sections, introduction: introduction)
    render(xml) do |zip|
      expect(styled(zip, "TOC1").join).to include("Foreword", "Scope")
      expect(styled(zip, "TOC2").join).to include("Purpose", "Middle")
      expect(styled(zip, "TOC3")).to be_empty
      field = part(zip, "word/document.xml").xpath("//w:instrText").map(&:text)
      expect(field.join).to include('TOC \\o "1-2"')
    end
  end

  it "turns landscape page breaks into sections without restarting numbering" do
    annex = ->(id, body) { clause(id, "Annex #{id}", body, tag: "annex") }
    annexes = annex.call("A",
                         "<p>One.</p><pagebreak orientation='landscape'/>") +
      annex.call("B", "<p>Two.</p><pagebreak orientation='portrait'/>") +
      annex.call("C", "<p>Three.</p>")
    render(presentation(annexes: annexes)) do |zip|
      body = sections(zip).drop(2)
      expect(body.map { |_, s| s.at_xpath("w:pgSz/@w:orient").text })
        .to eq(%w[portrait landscape portrait])
      expect(body.map { |_, s| s.at_xpath("w:pgNumType/@w:start")&.text })
        .to eq(["1", nil, nil])
      expect(body.map { |_, s| furniture(zip, s, "header", "default") })
        .to eq(%w[S-5A S-5A S-5A])
      # the section break already starts the page of the next annex
      body.drop(1).each do |blocks, _|
        expect(blocks.first.xpath(".//w:br[@w:type='page']")).to be_empty
      end
    end
  end

  # Presentation XML writes each reference twice: as written, then rendered.
  it "writes each reference with its own text once" do
    twin = lambda do |name, id, words|
      "<#{name} id='#{id}' target='scope'>#{words}</#{name}>" \
        "<semx element='#{name}' source='#{id}'>" \
        "<fmt-#{name == 'link' ? 'link' : 'xref'} target='scope'>#{words}" \
        "</fmt-#{name == 'link' ? 'link' : 'xref'}></semx>"
    end
    body = "<p>See #{twin.call('xref', 'r1', 'the scope')}, " \
           "#{twin.call('eref', 'r2', 'the source')} and " \
           "#{twin.call('link', 'r3', 'the site')}.</p>"
    render(presentation(sections: clause("scope", "Scope", body))) do |zip|
      lines = part(zip, "word/document.xml").xpath("//w:p").map { |p| text(p) }
      expect(lines).to include("See the scope, the source and the site.")
    end
  end

  it "keeps the words of formatting nested in struck or underlined text" do
    body = "<p><strike><strong>Code 19</strong> is returned</strike> and " \
           "<underline><em>under</em> lined</underline>.</p>"
    render(presentation(sections: clause("scope", "Scope", body))) do |zip|
      document = part(zip, "word/document.xml")
      expect(document.xpath("//w:p").map { |p| text(p) })
        .to include("Code 19 is returned and under lined.")
      expect(document.xpath("//w:r[w:rPr/w:strike]").map { |r| text(r) }.join)
        .to eq("Code 19is returned")
    end
  end

  it "keeps the paragraphs and note lists inside a figure" do
    figure = "<figure id='fig'><p>Drawn in words.</p><note id='n1'>" \
             "<ol id='o1'><li><p>Listed point.</p></li></ol></note></figure>"
    render(presentation(sections: clause("scope", "Scope", figure))) do |zip|
      lines = part(zip, "word/document.xml").xpath("//w:p").map { |p| text(p) }
      expect(lines.join(" ")).to include("Drawn in words.", "Listed point.")
    end
  end

  it "writes a .docx when asked for a .doc" do
    render(presentation, output: "out.doc") do |zip|
      expect(zip.find_entry("word/document.xml")).not_to be_nil
    end
  end
end
