require_relative "init"
require "metanorma/presentation"
require "metanorma-generic"

module Metanorma
  module Iho
    module Presentation
    # The canonical theme home carrying the flavor's publisher marks:
    # the flavor package's data/iho/outputs/theme/assets/ (mxg #34/#58),
    # with lib/metanorma/iho/themes/iho/assets/ as the legacy fallback.
    PACKAGE_LOGO_DIR =
      File.expand_path("../../../../data/iho/outputs/theme/assets", __dir__).freeze
    LEGACY_LOGO_DIR =
      File.expand_path("../../iho/themes/iho/assets", __dir__).freeze
    LOGO_DIR = (File.directory?(PACKAGE_LOGO_DIR) ?
      PACKAGE_LOGO_DIR : LEGACY_LOGO_DIR).freeze

    class XMLConvert < Metanorma::Generic::PresentationXMLConvert
      def presentation_xml_converter
        self.class.new(language: @lang, script: @script)
      end

      def initialize(options)
        super
        @libdir = File.dirname(__FILE__)
      end

      def norm_ref_entry_code(ordinal, _idents, _standard, _datefn, _bib)
        "[#{ordinal}]<tab/>"
      end

      def biblio_ref_entry_code(ordinal, _idents, _standard, _datefn, _bib)
        "[#{ordinal}]<tab/>"
      end

      def middle_title(docxml); end

      def section(docxml)
        dochistory(docxml)
        @xrefs.parse docxml
        super
      end

      UPDATE_RELATIONS = <<~XPATH.freeze
        //bibdata/relation[@type = 'updatedBy' or @type = 'merges' or @type = 'splits' or @type = 'hasDraft']/bibitem
      XPATH

      def dochistory(docxml)
        updates = docxml.xpath(ns(UPDATE_RELATIONS))
        updates.empty? and return
        ins = preface_insert_point(docxml)
        boilerplate = dochistory_boilerplate(docxml)
        generate_dochistory(updates, ins, boilerplate)
      end

      def dochistory_boilerplate(docxml)
        docxml.at(ns("//metanorma-extension/clause" \
          "[title[text() = 'document history']]/note[@type = 'boilerplate']"))
      end

      def preface_insert_point(docxml)
        docxml.at(ns("//preface")) || docxml.at(ns("//sections"))
          .add_previous_sibling("<preface> </preface>").first
      end

      def generate_dochistory(updates, ins, boilerplate)
        ret = updates.map { |u| generate_dochistory_row(u) }.flatten.join("\n")
        b = boilerplate&.children
        ins << <<~XML
          <clause #{add_id_text}>
          <title #{add_id_text}>#{@i18n.dochistory}</title>
          #{to_xml(b)}
          <table #{add_id_text} unnumbered="true"><thead>
          <tr #{add_id_text}><th #{add_id_text}>Version Number</th><th #{add_id_text}>Date</th><th #{add_id_text}>Author</th><th #{add_id_text}>Description</th></tr>
          </thead><tbody>
          #{ret}
          </tbody></table></clause>
        XML
      end

      def generate_dochistory_row(item)
        e = item.at(ns("./edition"))&.text
        date = dochistory_date(item)
        c = dochistory_contributors(item)
        desc = dochistory_description(item)
        <<~XML
          <tr #{add_id_text}><td #{add_id_text}>#{e}</td><td #{add_id_text}>#{date}</td><td #{add_id_text}>#{c}</td><td #{add_id_text}>#{desc}</td></tr>
        XML
      end

      def dochistory_date(item)
        d = item.at(ns("./date[@type = 'updated']")) ||
          item.at(ns("./date[@type = 'published']")) ||
          item.at(ns("./date[@type = 'issued']")) or return ""
        ddMMMyyyy(d.text.strip)
      end

      def dochistory_contributors(item)
        item.xpath(ns("./contributor")).map do |c|
          dochistory_contributor(c)
        end.join(", ")
      end

      def dochistory_contributor(contrib)
        ret = contrib.at(ns("./organization/abbreviation")) ||
          contrib.at(ns("./organization/subdivision")) ||
          contrib.at(ns("./organization/name")) ||
          contrib.at(ns("./person/name/abbreviation")) ||
          contrib.at(ns("./person/name/completename"))
        ret and return ret.text
        format_personalname(contrib)
      end

      def format_personalname(contrib)
        require_relative "../citation_style"

        Metanorma::Iho::CitationStyle.new
          .creator_names("<bibitem type='book'>#{contrib.to_xml}</bibitem>")
      end

      def dochistory_description(item)
        d = item.xpath(ns("./amend/description"))
        d.empty? and return ""
        d.map { |d1| semx_fmt_dup(d1).to_xml }.join("\n")
      end

      def ddMMMyyyy(isodate)
        Metanorma::I18n::ExtendedDateFormatter.format_iso_date(
          isodate,
          lang: @lang,
          year: "%Y",
          year_month: "%B %Y",
          full: "%d %B %Y",
        )
      end

      def omit_docid_prefix(prefix)
        prefix == "IHO" and return true
        super
      end

      def term1(elem); end

      def termsource1(elem)
        elem.parent.nil? and return
        super
      end

      def termsource_label(elem, sources)
        elem.at("./ancestor::xmlns:term") or return
        elem.replace(l10n("[#{sources}]"))
      end

      def termcleanup(docxml)
        collapse_term docxml
        super
      end

      def collapse_term(docxml)
        docxml.xpath(ns("//term")).each { |t| collapse_term1(t) }
      end

      def collapse_term1(term)
        defn = term.at(ns("./fmt-definition")) or return
        source = term.at(ns("./fmt-termsource")) or return
        defn.elements.last << source.children
        source.remove
      end

      def clausedelim
        ""
      end

      # Continue [n] reference numbering from normative into informative
      # references, so ordinals stay unique document-wide.
      def bibliography_bibitem_tag(docxml)
        i = 0
        [true, false].each do |norm|
          docxml.xpath(ns("//references[@normative = '#{norm}']")).each do |r|
            i = bibliography_bibitem_tag1(r, i, norm)
          end
        end
      end

      def ul_label_list(_elem)
        %w(&#x2022; &#x2014; &#x6f;)
      end

      def bibliography_bibitem_tag1(ref, idx, norm)
        ref.xpath(ns("./bibitem")).each do |b|
          implicit_reference(b) and next
          # display ordinal biblio tags whatever the supress-identifier status
          # b["suppress_identifier"] == "true" and next
          idx += 1 unless b["hidden"]
          insert_biblio_tag(b, idx, !norm, standard?(b))
        end
        idx
      end

      def bibdata_i18n(bibdata)
        super
        bibdata_logos(bibdata)
      end

      def bibdata_logos(bibdata)
        iho = bibdata.at(ns("./contributor[role/@type = 'publisher']/" \
                  "organization[abbreviation = 'IHO']")) or return
        lang = %w(en fr es).include?(@lang) ? @lang : "en"
        svgs = { full: logo_svg("iho-logo_iho-#{lang}.svg"),
                 desc: logo_svg("iho-logo_iho-tile-desc-#{lang}.svg"),
                 mark: logo_svg("iho-logo_iho-tile-mark-#{lang}.svg"),
                 sign: logo_svg("iho-logo_iho-tile-sign.svg") }
        svgs.each do |k, v|
          iho << <<~XML
            <logo type="#{k}"><image src="" mimetype="image/svg+xml">#{v}</image></logo>
          XML
        end
      end

      # The flavor's marks live in the canonical theme home
      # (lib/metanorma/iho/themes/iho/assets/, metanorma-iho#616); the
      # legacy isodoc cover pipeline reads the same files from there.
      # Same load semantics as IsoDoc's svg_load: nil when the file is
      # missing, XML prolog stripped for inline embedding.
      def logo_svg(filename)
        path = File.join(LOGO_DIR, filename)
        return unless File.exist?(path)

        File.read(path).sub('<?xml version="1.0" encoding="UTF-8"?>', "")
      end

      include Init
    end
    end
  end
end
