require "spec_helper"
require "fileutils"

OPTIONS = [backend: :iho, header_footer: true].freeze

RSpec.describe Metanorma::Iho do
  it "has a version number" do
    expect(Metanorma::Iho::VERSION).not_to be nil
  end

  it "processes a blank document" do
    input = <<~"INPUT"
      #{ASCIIDOC_BLANK_HDR}
    INPUT

    output = <<~"OUTPUT"
          #{BLANK_HDR}
      <sections/>
      </metanorma>
    OUTPUT

    expect(strip_guid(Asciidoctor.convert(input, *OPTIONS)))
      .to be_xml_equivalent_to output
  end

  it "converts a blank document" do
    input = <<~"INPUT"
      = Document title
      Author
      :docfile: test.adoc
      :novalid:
    INPUT

    output = <<~"OUTPUT"
          #{BLANK_HDR}
      <sections/>
      </metanorma>
    OUTPUT

    FileUtils.rm_f "test.html"
    FileUtils.rm_f "test.doc"
    FileUtils.rm_f "test.pdf"
    expect(strip_guid(Asciidoctor.convert(input, *OPTIONS)))
      .to be_equivalent_to output
    expect(File.exist?("test.html")).to be true
    expect(File.exist?("test.doc")).to be true
    expect(File.exist?("test.pdf")).to be true
  end

  it "processes default metadata" do
    input = <<~"INPUT"
      = Document title
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :docnumber: 1000
      :doctype: standard
      :edition: 2
      :revdate: 2000-01-01
      :draft: 3.4
      :committee: hssc
      :workgroup: WG1
      :committee_2: ircc
      :workgroup_2: WG2
      :committee_3: hssc
      :workgroup_3: WG3
      :copyright-year: 2001
      :status: working-draft
      :language: en
      :title: Main Title
      :security: Client Confidential
      :recipient: tbd@example.com
      :implemented-date: 2000-01-01
      :obsoleted-date: 2001-01-01
      :comment-from: 2010-01-01
      :comment-to: 2011-01-01
      :series: B

    INPUT

    output = <<~"OUTPUT"
      <metanorma xmlns="https://www.metanorma.org/ns/standoc" type="semantic" version="#{Metanorma::Iho::VERSION}" flavor="iho">
      <bibdata type="standard">
        <title language="en" type="main">Main Title</title>
        <title language="en" type="title-main">Main Title</title>
      <docidentifier primary="true" type="IHO">B-1000(WD)</docidentifier>
      <docnumber>1000</docnumber>
       <date type='implemented'>
         <on>2000-01-01</on>
       </date>
       <date type='obsoleted'>
         <on>2001-01-01</on>
       </date>
       <date type='updated'>
         <on>2000-01-01</on>
       </date>
        <contributor>
          <role type="author"/>
          <organization>
            <name>International Hydrographic Organization</name>
            <abbreviation>IHO</abbreviation>
          </organization>
        </contributor>
      <contributor>
         <role type="author">
            <description>committee</description>
         </role>
         <organization>
            <name>International Hydrographic Organization</name>
            <subdivision type="Committee">
               <name>hssc</name>
            </subdivision>
            <subdivision type="Workgroup">
               <name>WG1</name>
            </subdivision>
         </organization>
      </contributor>
      <contributor>
         <role type="author">
            <description>committee</description>
         </role>
         <organization>
            <name>International Hydrographic Organization</name>
            <subdivision type="Committee">
               <name>ircc</name>
            </subdivision>
            <subdivision type="Workgroup">
               <name>WG2</name>
            </subdivision>
         </organization>
      </contributor>
      <contributor>
         <role type="author">
            <description>committee</description>
         </role>
         <organization>
            <name>International Hydrographic Organization</name>
            <subdivision type="Committee">
               <name>hssc</name>
            </subdivision>
            <subdivision type="Workgroup">
               <name>WG3</name>
            </subdivision>
         </organization>
      </contributor>
        <contributor>
          <role type="publisher"/>
          <organization>
            <name>International Hydrographic Organization</name>
            <abbreviation>IHO</abbreviation>
          </organization>
        </contributor>
        <edition>2</edition>
      <version>3.4</version>
        <language>en</language>
        <script>Latn</script>
        <status>
          <stage abbreviation="WD">working-draft</stage>
        </status>
        <copyright>
          <from>2001</from>
          <owner>
            <organization>
              <name>International Hydrographic Organization</name>
              <abbreviation>IHO</abbreviation>
            </organization>
          </owner>
        </copyright>
        <series type='main'>
        <title>Bathymetric</title>
        <abbreviation>B</abbreviation>
      </series>
        <ext>
        <doctype>standard</doctype>
        <flavor>iho</flavor>
                   <structuredidentifier>
            <docnumber>1000</docnumber>
         </structuredidentifier>
                   <editorialgroup>
          <committee>
            <abbreviation>HSSC</abbreviation>
          </committee>
          <workgroup>
            <abbreviation>WG1</abbreviation>
          </workgroup>
        </editorialgroup>
                   <editorialgroup>
          <committee>
            <abbreviation>IRCC</abbreviation>
          </committee>
          <workgroup>
            <abbreviation>WG2</abbreviation>
          </workgroup>
        </editorialgroup>
                   <editorialgroup>
          <committee>
            <abbreviation>HSSC</abbreviation>
          </committee>
          <workgroup>
            <abbreviation>WG3</abbreviation>
          </workgroup>
        </editorialgroup>
                   <commentperiod>
        <from>2010-01-01</from>
        <to>2011-01-01</to>
      </commentperiod>
        </ext>
      </bibdata>
                         <metanorma-extension>
      <semantic-metadata>
         <stage-published>false</stage-published>
      </semantic-metadata>
           <presentation-metadata>
         <toc-heading-levels>2</toc-heading-levels>
         <html-toc-heading-levels>2</html-toc-heading-levels>
         <doc-toc-heading-levels>2</doc-toc-heading-levels>
         <pdf-toc-heading-levels>2</pdf-toc-heading-levels>
           </presentation-metadata>
         </metanorma-extension>
          #{BOILERPLATE.sub(/International Hydrographic Organization #{Date.today.year}/, 'International Hydrographic Organization 2001')}
      <sections/>
      </metanorma>
    OUTPUT

    expect(strip_guid(Asciidoctor
      .convert(input, *OPTIONS)))
      .to be_xml_equivalent_to output
  end

  it "processes part, annex, appendix, supplement" do
    input = <<~INPUT
      = Document title
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :docnumber: 1000
      :doctype: standard
      :language: en
      :title: Main Title
      :title-part: Part Title
      :title-annex: Annex Title
      :title-appendix: Appendix Title
      :title-supplement: Supplement Title
      :semantic-metadata-annex-informative: true
      :partnumber: 1
      :annex-id: B
      :appendix-id: 3
      :supplement-id: 4
    INPUT
    output = <<~OUTPUT
      <metanorma xmlns="https://www.metanorma.org/ns/standoc" type="semantic" version="#{Metanorma::Iho::VERSION}" flavor="iho">
          <bibdata type="standard">
             <title language="en" type="main">Main Title, Part 1: Part Title, Annex B (Informative) Annex Title, Appendix 3: Appendix Title, Supplement 4: Supplement Title</title>
             <title language="en" type="title-main">Main Title</title>
      <title language="en" type="title-appendix">Appendix 3: Appendix Title</title>
      <title language="en" type="title-annex">Annex B (Informative) Annex Title</title>
      <title language="en" type="title-part">Part 1: Part Title</title>
      <title language="en" type="title-supplement">Supplement 4: Supplement Title</title>
      <title language="en" type="title-part-prefix">Part 1</title>
      <title language="en" type="title-annex-prefix">Annex B</title>
      <title language="en" type="title-appendix-prefix">Appendix 3</title>
      <title language="en" type="title-supplement-prefix">Supplement 4</title>
             <docidentifier primary="true" type="IHO">S-1000 Appendix 3 Part 1 Annex B Suppl 4</docidentifier>
             <docidentifier type="IHO-parent-document">S-1000</docidentifier>
             <docnumber>1000</docnumber>
             <contributor>
                <role type="author"/>
                <organization>
                   <name>International Hydrographic Organization</name>
                   <abbreviation>IHO</abbreviation>
                </organization>
             </contributor>
             <contributor>
                <role type="publisher"/>
                <organization>
                   <name>International Hydrographic Organization</name>
                   <abbreviation>IHO</abbreviation>
                </organization>
             </contributor>
             <language>en</language>
             <script>Latn</script>
             <status>
                <stage>in-force</stage>
             </status>
        <copyright>
          <from>#{Date.today.year}</from>
          <owner>
            <organization>
              <name>International Hydrographic Organization</name>
              <abbreviation>IHO</abbreviation>
            </organization>
          </owner>
        </copyright>
        <ext>
        <doctype>standard</doctype>
        <flavor>iho</flavor>
        <structuredidentifier>
                           <docnumber>1000</docnumber>
                   <part>1</part>
                   <appendixid>3</appendixid>
                   <annexid>B</annexid>
                   <supplementid>4</supplementid>
                   </structuredidentifier>
        </ext>
      </bibdata>
                         <metanorma-extension>
                               <semantic-metadata>
         <stage-published>true</stage-published>
          <annex-informative>true</annex-informative>
      </semantic-metadata>
           <presentation-metadata>
                    <toc-heading-levels>2</toc-heading-levels>
         <html-toc-heading-levels>2</html-toc-heading-levels>
         <doc-toc-heading-levels>2</doc-toc-heading-levels>
         <pdf-toc-heading-levels>2</pdf-toc-heading-levels>
           </presentation-metadata>
         </metanorma-extension>
              #{BOILERPLATE}
      <sections/>
      </metanorma>
    OUTPUT
    expect(strip_guid(Asciidoctor
      .convert(input, *OPTIONS)))
      .to be_xml_equivalent_to output

    expect(strip_guid(Asciidoctor.convert(
      input.sub(":semantic-metadata-annex-informative: true\n", ""), *OPTIONS)))
      .to be_xml_equivalent_to output
      .gsub("Annex B (Informative) Annex Title", "Annex B Annex Title")
      .sub(%r{<annex-informative>.*</annex-informative>}m, "")
  end

  it "processes committee-draft" do
    input = <<~INPUT
      = Document title
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :docnumber: 1000
      :doctype: standard
      :edition: 2
      :revdate: 2000-01-01
      :draft: 3.4
      :status: committee-draft
      :iteration: 3
      :language: en
      :title: Main Title
    INPUT
    output = <<~OUTPUT
              <metanorma xmlns="https://www.metanorma.org/ns/standoc" type="semantic" version="#{Metanorma::Iho::VERSION}" flavor="iho">
      <bibdata type="standard">
      <title language="en" type="main">Main Title</title>
      <title language="en" type="title-main">Main Title</title>
        <docidentifier primary="true" type="IHO">S-1000</docidentifier>
        <docnumber>1000</docnumber>
        <date type="updated"><on>2000-01-01</on></date>
        <contributor>
          <role type="author"/>
          <organization>
            <name>International Hydrographic Organization</name>
            <abbreviation>IHO</abbreviation>
          </organization>
        </contributor>
        <contributor>
          <role type="publisher"/>
          <organization>
            <name>International Hydrographic Organization</name>
            <abbreviation>IHO</abbreviation>
          </organization>
        </contributor>
        <edition>2</edition>
      <version>3.4</version>
        <language>en</language>
        <script>Latn</script>
        <status>
          <stage>committee-draft</stage>
          <iteration>3</iteration>
        </status>
        <copyright>
          <from>#{Date.today.year}</from>
          <owner>
            <organization>
              <name>International Hydrographic Organization</name>
              <abbreviation>IHO</abbreviation>
            </organization>
          </owner>
        </copyright>
        <ext>
        <doctype>standard</doctype>
        <flavor>iho</flavor>
         <structuredidentifier>
            <docnumber>1000</docnumber>
         </structuredidentifier>
        </ext>
      </bibdata>
                         <metanorma-extension>
           <semantic-metadata>
         <stage-published>false</stage-published>
      </semantic-metadata>
           <presentation-metadata>
                    <toc-heading-levels>2</toc-heading-levels>
         <html-toc-heading-levels>2</html-toc-heading-levels>
         <doc-toc-heading-levels>2</doc-toc-heading-levels>
         <pdf-toc-heading-levels>2</pdf-toc-heading-levels>
           </presentation-metadata>
         </metanorma-extension>
              #{BOILERPLATE}
      <sections/>
      </metanorma>
    OUTPUT
    expect(strip_guid(Asciidoctor
      .convert(input, *OPTIONS)))
      .to be_xml_equivalent_to output
  end

  it "processes edition components" do
    input = <<~INPUT
      = Document title
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :docnumber: 1000
      :edition: 2
      :edition-major: 3
    INPUT
    xml = Nokogiri::XML(Asciidoctor
      .convert(input, *OPTIONS))
    expect(xml.at("//xmlns:edition").text)
      .to be_equivalent_to "3"

    input = <<~INPUT
      = Document title
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :docnumber: 1000
      :edition: 2
      :edition-minor: 3
    INPUT
    output <<~OUTPUT
      <metanorma xmlns="https://www.metanorma.org/ns/standoc" type="semantic" version="#{Metanorma::Iho::VERSION}" flavor="iho">
      </iso-standard>
    OUTPUT
    xml = Nokogiri::XML(Asciidoctor
      .convert(input, *OPTIONS))
    expect(xml.at("//xmlns:edition").text)
      .to be_equivalent_to "2"

    input = <<~INPUT
      = Document title
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :docnumber: 1000
      :edition-major: 3
      :edition-minor: 4
      :edition-patch: 5
    INPUT
    output <<~OUTPUT
      <metanorma xmlns="https://www.metanorma.org/ns/standoc" type="semantic" version="#{Metanorma::Iho::VERSION}">
      </iso-standard>
    OUTPUT
    xml = Nokogiri::XML(Asciidoctor
      .convert(input, *OPTIONS))
    expect(xml.at("//xmlns:edition").text)
      .to be_equivalent_to "3.4.5"

    input = <<~INPUT
      = Document title
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :docnumber: 1000
      :edition-major: 3
      :edition-patch: 5
    INPUT
    output <<~OUTPUT
      <metanorma xmlns="https://www.metanorma.org/ns/standoc" type="semantic" version="#{Metanorma::Iho::VERSION}" flavor="iho">
      </iso-standard>
    OUTPUT
    xml = Nokogiri::XML(Asciidoctor
      .convert(input, *OPTIONS))
    expect(xml.at("//xmlns:edition").text)
      .to be_equivalent_to "3"
  end

  it "strips inline header" do
    input = <<~"INPUT"
      #{ASCIIDOC_BLANK_HDR}
      This is a preamble

      == Section 1
    INPUT

    output = <<~"OUTPUT"
      #{BLANK_HDR}
               <preface><foreword id="_" obligation="informative">
           <title id="_">Foreword</title>
           <p id="_">This is a preamble</p>
         </foreword></preface><sections>
         <clause id="_" obligation="normative">
           <title id="_">Section 1</title>
         </clause></sections>
         </metanorma>
    OUTPUT

    expect(strip_guid(Asciidoctor.convert(input, *OPTIONS)))
      .to be_xml_equivalent_to output
  end

  it "uses default fonts" do
    input = <<~"INPUT"
      = Document title
      Author
      :docfile: test.adoc
      :novalid:
      :no-pdf:
    INPUT

    FileUtils.rm_f "test.html"
    Asciidoctor.convert(input, *OPTIONS)

    html = File.read("test.html", encoding: "utf-8")
    expect(html).to match(%r[\bpre[^{]+\{[^}]+font-family: "Fira Code"]m)
    expect(html).to match(%r[ div[^{]+\{[^}]+font-family: "?-apple-system"?, "?BlinkMacSystemFont"?, "?Segoe UI"?]m)
    expect(html).to match(%r[h1, h2, h3, h4, h5, h6 \{[^}]+font-family: "?-apple-system"?, "?BlinkMacSystemFont"?, "?Segoe UI"?]m)
  end

  it "uses specified fonts" do
    input = <<~"INPUT"
      = Document title
      Author
      :docfile: test.adoc
      :novalid:
      :script: Hans
      :body-font: Zapf Chancery
      :header-font: Comic Sans
      :monospace-font: Andale Mono
      :no-pdf:
    INPUT

    FileUtils.rm_f "test.html"
    Asciidoctor.convert(input, *OPTIONS)

    html = File.read("test.html", encoding: "utf-8")
    expect(html).to match(%r[\bpre[^{]+\{[^{]+font-family: "?Andale Mono"?;]m)
    expect(html).to match(%r[ div[^{]+\{[^}]+font-family: "?Zapf Chancery"?;]m)
    expect(html).to match(%r[h1, h2, h3, h4, h5, h6 \{[^}]+font-family: "?Comic Sans"?;]m)
  end

  it "processes appendixes" do
    input = <<~"INPUT"
      #{ASCIIDOC_BLANK_HDR}

      [appendix]
      == Annex

      === Annex A.1

      [%appendix]
      === Appendix 1

    INPUT

    output = <<~"OUTPUT"
          #{BLANK_HDR}
      <sections> </sections>
      <annex id='_' obligation='normative'>
        <title id="_">Annex</title>
        <clause id='_' obligation='normative'>
          <title id="_">Annex A.1</title>
        </clause>
        <appendix id='_' obligation='normative'>
          <title id="_">Appendix 1</title>
        </appendix>
      </annex>
      </metanorma>
    OUTPUT

    expect(strip_guid(Asciidoctor.convert(input, *OPTIONS)))
      .to be_xml_equivalent_to output
  end

  it "processes document history in Metanorma Extension" do
    input = <<~"INPUT"
      #{ASCIIDOC_BLANK_HDR}

      [.preface]
      == misc-container

      === document history

      [.boilerplate]
      --
      Changes to this Specification are coordinated by the IHO S-100 Working Group. New
      editions will be made available via the IHO website. Maintenance of the Specification
      shall conform to IHO Resolution 2/2007 (as amended).
      --

      [source,yaml]
      ----
      - date:
        - type: published
          value:  2012-04
        edition: 1.0.0
        contributor:
        - organization:
            name: International Hydrographic Organization
            subdivision: Transfer Standard Maintenance and Application Development
            abbreviation: TSMAD
          role:
            type: publisher
        amend:
          - description: Approved edition of S-102
      - date:
        - type: published
          value:  2017-03
        edition: 2.0.0
        contributor:
        - organization:
            name: International Hydrographic Organization
            subdivision: S-102 Project Team
            abbreviation: S-102PT
          role:
            type: publisher
        amend:
          description: >
            Updated clause 4.0 and 12.0.

            Populated clause 9.0 and Annex B.
          location:
            - clause=4.0
            - clause=12.0
            - clause=9.0
            - annex=B
      - date:
        - type: updated
          value:  2017-05
        edition: 2.0.0
        contributor:
        - organization:
            name: International Hydrographic Organization
            subdivision: S-102 Project Team
            abbreviation: S-102PT
          role:
            type: publisher
        amend:
          description: >
            Modified clause 9.0 based on feedback at S-100WG2 meeting.
          location:
            - clause=9.0
      - date:
        - type: updated
          value:  2018-02
        edition: 2.0.0
        contributor:
        - organization:
            name: International Hydrographic Organization
            subdivision: S-102 Project Team
            abbreviation: S-102PT
          role:
            type: publisher
        amend:
          description: >
            Modified clause 9.0. Deleted contents of Annex B in preparation for updated S-100 Part 10C guidance. Added Annex F: S-102 Dataset Size and Production, Annex G: Gridding Example, Annex H: Statement added for Multi-Resolution Gridding, Annex I: Statement for future S-102 Tiling.
          location:
            - clause=9.0
            - annex=B
            - annex=F
            - annex=G
            - annex=H
            - annex=I
      - date:
        - type: updated
          value:  2018-06
        edition: 2.0.0
        contributor:
        - organization:
            name: International Hydrographic Organization
            subdivision: S-102 Project Team
            abbreviation: S-102PT
          role:
            type: publisher
        amend:
          description: |
            Modifications to align with S-100 v4.0.0, S-100 Part 10c development, and actions from 4th April S-102 Project Team Meeting.

            Modified content throughout the following sections:

            * Clause 1, 3, 4, 5, 6, 9, 10, 11, and 12.
            * Annexes A, B, D, F, G, and I.
          location:
            - clause=1
            - clause=3
            - clause=4
            - clause=5
            - clause=6
            - clause=9
            - clause=10
            - clause=11
            - clause=12
            - annex=A
            - annex=B
            - annex=D
            - annex=F
            - annex=G
            - annex=I
      ----
    INPUT
    output = <<~"OUTPUT"
      <bibdata type="standard">
         <title language="en" type="main">Document title</title>
        <contributor>
          <role type="author"/>
          <organization>
            <name>International Hydrographic Organization</name>
            <abbreviation>IHO</abbreviation>
          </organization>
        </contributor>
        <contributor>
          <role type="publisher"/>
          <organization>
            <name>International Hydrographic Organization</name>
            <abbreviation>IHO</abbreviation>
          </organization>
        </contributor>
        <language>en</language>
        <script>Latn</script>
        <status>
          <stage>in-force</stage>
        </status>
        <copyright>
          <from>#{Date.today.year}</from>
          <owner>
            <organization>
              <name>International Hydrographic Organization</name>
              <abbreviation>IHO</abbreviation>
            </organization>
          </owner>
        </copyright>
        <relation type="updatedBy">
          <bibitem>
            <date type="published">
              <on>2012-04</on>
            </date>
            <contributor>
              <role type="publisher"/>
              <organization>
                <name>International Hydrographic Organization</name>
                <subdivision><name>Transfer Standard Maintenance and Application Development</name></subdivision>
                <abbreviation>TSMAD</abbreviation>
              </organization>
            </contributor>
            <edition>1.0.0</edition>
            <amend change="modify">
              <description>
                <p id="_">Approved edition of S-102</p>
              </description>
            </amend>
          </bibitem>
        </relation>
        <relation type="updatedBy">
          <bibitem>
            <date type="published">
              <on>2017-03</on>
            </date>
            <contributor>
              <role type="publisher"/>
              <organization>
                <name>International Hydrographic Organization</name>
                <subdivision><name>S-102 Project Team</name></subdivision>
                <abbreviation>S-102PT</abbreviation>
              </organization>
            </contributor>
            <edition>2.0.0</edition>
            <amend change="modify">
              <description>
                <p id="_">Updated clause 4.0 and 12.0. Populated clause 9.0 and Annex B.</p>
              </description>
              <location>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>4.0</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>12.0</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>9.0</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>B</referenceFrom>
                  </locality>
                </localityStack>
              </location>
            </amend>
          </bibitem>
        </relation>
        <relation type="updatedBy">
          <bibitem>
            <date type="updated">
              <on>2017-05</on>
            </date>
            <contributor>
              <role type="publisher"/>
              <organization>
                <name>International Hydrographic Organization</name>
                <subdivision><name>S-102 Project Team</name></subdivision>
                <abbreviation>S-102PT</abbreviation>
              </organization>
            </contributor>
            <edition>2.0.0</edition>
            <amend change="modify">
              <description>
                <p id="_">Modified clause 9.0 based on feedback at S-100WG2 meeting.</p>
              </description>
              <location>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>9.0</referenceFrom>
                  </locality>
                </localityStack>
              </location>
            </amend>
          </bibitem>
        </relation>
        <relation type="updatedBy">
          <bibitem>
            <date type="updated">
              <on>2018-02</on>
            </date>
            <contributor>
              <role type="publisher"/>
              <organization>
                <name>International Hydrographic Organization</name>
                <subdivision><name>S-102 Project Team</name></subdivision>
                <abbreviation>S-102PT</abbreviation>
              </organization>
            </contributor>
            <edition>2.0.0</edition>
            <amend change="modify">
              <description>
                <p id="_">Modified clause 9.0. Deleted contents of Annex B in preparation for updated S-100 Part 10C guidance. Added Annex F: S-102 Dataset Size and Production, Annex G: Gridding Example, Annex H: Statement added for Multi-Resolution Gridding, Annex I: Statement for future S-102 Tiling.</p>
              </description>
              <location>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>9.0</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>B</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>F</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>G</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>H</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>I</referenceFrom>
                  </locality>
                </localityStack>
              </location>
            </amend>
          </bibitem>
        </relation>
        <relation type="updatedBy">
          <bibitem>
            <date type="updated">
              <on>2018-06</on>
            </date>
            <contributor>
              <role type="publisher"/>
              <organization>
                <name>International Hydrographic Organization</name>
                <subdivision><name>S-102 Project Team</name></subdivision>
                <abbreviation>S-102PT</abbreviation>
              </organization>
            </contributor>
            <edition>2.0.0</edition>
            <amend change="modify">
              <description>
                <p id="_">Modifications to align with S-100 v4.0.0, S-100 Part 10c development, and actions from 4th April S-102 Project Team Meeting.</p>
                <p id="_">Modified content throughout the following sections:</p>
                <ul id="_">
                  <li>
                    <p id="_">Clause 1, 3, 4, 5, 6, 9, 10, 11, and 12.</p>
                  </li>
                  <li>
                    <p id="_">Annexes A, B, D, F, G, and I.</p>
                  </li>
                </ul>
              </description>
              <location>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>1</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>3</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>4</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>5</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>6</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>9</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>10</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>11</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="clause">
                    <referenceFrom>12</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>A</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>B</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>D</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>F</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>G</referenceFrom>
                  </locality>
                </localityStack>
                <localityStack>
                  <locality type="annex">
                    <referenceFrom>I</referenceFrom>
                  </locality>
                </localityStack>
              </location>
            </amend>
          </bibitem>
        </relation>
        <ext>
          <doctype>standard</doctype>
        <flavor>iho</flavor>
        </ext>
      </bibdata>
    OUTPUT
    xml = Nokogiri::XML(Asciidoctor.convert(input, *OPTIONS))
    bibdata = xml.at("//xmlns:bibdata")
    expect(strip_guid(bibdata.to_xml)).to be_xml_equivalent_to output
    output = <<~OUTPUT
       <clause id="_" obligation="normative">
          <title id="_">document history</title>
          <note id="_" type="boilerplate">
             <p id="_">Changes to this Specification are coordinated by the IHO S-100 Working Group. New
       editions will be made available via the IHO website. Maintenance of the Specification
       shall conform to IHO Resolution 2/2007 (as amended).</p>
          </note>
          <sourcecode id="_" lang="yaml">
             <body>- date:
         - type: published
           value:  2012-04
         edition: 1.0.0
         contributor:
         - organization:
             name: International Hydrographic Organization
             subdivision: Transfer Standard Maintenance and Application Development
             abbreviation: TSMAD
           role:
             type: publisher
         amend:
           - description: Approved edition of S-102
       - date:
         - type: published
           value:  2017-03
         edition: 2.0.0
         contributor:
         - organization:
             name: International Hydrographic Organization
             subdivision: S-102 Project Team
             abbreviation: S-102PT
           role:
             type: publisher
         amend:
           description: &gt;
             Updated clause 4.0 and 12.0.
     
             Populated clause 9.0 and Annex B.
           location:
             - clause=4.0
             - clause=12.0
             - clause=9.0
             - annex=B
       - date:
         - type: updated
           value:  2017-05
         edition: 2.0.0
         contributor:
         - organization:
             name: International Hydrographic Organization
             subdivision: S-102 Project Team
             abbreviation: S-102PT
           role:
             type: publisher
         amend:
           description: &gt;
             Modified clause 9.0 based on feedback at S-100WG2 meeting.
           location:
             - clause=9.0
       - date:
         - type: updated
           value:  2018-02
         edition: 2.0.0
         contributor:
         - organization:
             name: International Hydrographic Organization
             subdivision: S-102 Project Team
             abbreviation: S-102PT
           role:
             type: publisher
         amend:
           description: &gt;
             Modified clause 9.0. Deleted contents of Annex B in preparation for updated S-100 Part 10C guidance. Added Annex F: S-102 Dataset Size and Production, Annex G: Gridding Example, Annex H: Statement added for Multi-Resolution Gridding, Annex I: Statement for future S-102 Tiling.
           location:
             - clause=9.0
             - annex=B
             - annex=F
             - annex=G
             - annex=H
             - annex=I
       - date:
         - type: updated
           value:  2018-06
         edition: 2.0.0
         contributor:
         - organization:
             name: International Hydrographic Organization
             subdivision: S-102 Project Team
             abbreviation: S-102PT
           role:
             type: publisher
         amend:
           description: |
             Modifications to align with S-100 v4.0.0, S-100 Part 10c development, and actions from 4th April S-102 Project Team Meeting.
     
             Modified content throughout the following sections:
     
             * Clause 1, 3, 4, 5, 6, 9, 10, 11, and 12.
             * Annexes A, B, D, F, G, and I.
           location:
             - clause=1
             - clause=3
             - clause=4
             - clause=5
             - clause=6
             - clause=9
             - clause=10
             - clause=11
             - clause=12
             - annex=A
             - annex=B
             - annex=D
             - annex=F
             - annex=G
             - annex=I</body>
          </sourcecode>
       </clause>
    OUTPUT
    misc = xml.at("//xmlns:metanorma-extension/xmlns:clause")
    expect(strip_guid(misc.to_xml))
      .to be_equivalent_to output
  end

  # IHO M3-E-2026 standardisation stages (metanorma-iho#553): the stage
  # abbreviation renders inside the document identifier, so a document
  # at a development stage is identifiable in itself.
  %w[concept-proposal proposal-development working-draft
     endorsement-draft approval-draft].zip(%w[CP PD WD ED AD])
    .each do |stage, abbr|
    it "renders the M-3 2026 #{stage} (#{abbr}) stage in the document identifier" do
      input = <<~INPUT
        = Document title
        Author
        :docfile: test.adoc
        :nodoc:
        :novalid:
        :docnumber: 102
        :doctype: standard
        :status: #{stage}
        :language: en
        :title: Test

        Paragraph.
      INPUT
      xml = Nokogiri::XML(Asciidoctor.convert(input, backend: :iho,
                                                    header_footer: true))
      expect(xml.at("//xmlns:bibdata/xmlns:docidentifier").text)
        .to eq("S-102(#{abbr})")
      expect(xml.at("//xmlns:bibdata/xmlns:status/xmlns:stage").text)
        .to eq(stage)
    end
  end
end

RSpec.describe "report doctype" do
  # mn-samples-iala#16: the report taste doctype maps onto this base's
  # report doctype; the base vocabulary must accept it or the compile
  # lints "not a legal document type" and silently records standard.
  it "records :doctype: report without reverting to the default" do
    input = <<~"INPUT"
      = Workshop report
      Author
      :docfile: test.adoc
      :nodoc:
      :novalid:
      :docnumber: 1000
      :doctype: report
      :copyright-year: 2026
      :language: en
      :title: Workshop report

      Text.
    INPUT
    xml = Nokogiri::XML(Asciidoctor.convert(input, *OPTIONS))
    expect(xml.at("//xmlns:doctype").text).to eq("report")
  end
end
