require_relative "specification_number"

module Metanorma
  module Iho
    class Cleanup < ::Metanorma::Generic::Cleanup
      extend Forwardable

      # Boilerplate is selected by document language (en/fr/es,
      # metanorma-iho#566); any other language keeps the English IHO
      # boilerplate rather than falling through to the standoc default.
      def boilerplate_file(xmldoc)
        f = configuration.boilerplate
        f.is_a?(Hash) && !f[@lang] && f["en"] and
          return @conv.baselocation(f["en"])
        super
      end

      def bibdata_docidentifier_cleanup(isoxml)
        bibdata_docidentifier_i18n(isoxml)
        super
      end

      def bibdata_docidentifier_i18n(isoxml)
        id, parts = bibdata_docidentifier_i18n_prep(isoxml)
        (parts.empty? || id.nil?) and return
        id_alt = id.dup
        id.next = id_alt
        id["type"] and id_alt["type"] = "#{id["type"]}-parent-document"
        id_alt.delete("primary")
        bibdata_docidentifier_enhance(id, parts)
      end

      def bibdata_docidentifier_i18n_prep(isoxml)
        # Mutate the identifier the document actually carries
        # (metanorma-iho#577): a document compiled under a taste carries
        # that taste's organisation type on its primary docidentifier,
        # so a hardcoded type string is not a legal match key.
        id = isoxml.at("//bibdata/docidentifier[@primary = 'true']") ||
          isoxml.at("//bibdata/docidentifier")
        parts = %w(appendixid annexid part supplementid)
          .each_with_object({}) do |w, m|
          dn = isoxml.at("//bibdata/ext/structuredidentifier/#{w}") and
            m[w] = dn.text
        end
        [id, parts]
      end

      ID_LABELS = {
        appendixid: "Appendix",
        annexid: "Annex",
        part: "Part",
        supplementid: "Suppl",
      }.freeze

      # not language-specific, just space-delimited
      def bibdata_docidentifier_enhance(id, parts)
        ret = %w(appendixid part annexid supplementid)
          .each_with_object([]) do |w, m|
          p = parts[w] and m << "#{ID_LABELS[w.to_sym]} #{p}"
        end
        id.children = "#{id.text} #{ret.join(' ')}"
      end

      S4_DOCNUMBER = "4".freeze

      SECTION_NUMBER_PREFIX = /
        \A(?:Section|Sección)[[:space:]]+
        (?<number>\d00)
        [[:space:]]*[-–—][[:space:]]*
      /x

      FIRST_WORD = /\A(?<number>\S+)(?:[[:space:]]+|\z)/

      AUTONUMBERED_CLAUSES =
        "//sections//clause[title]" \
        "[not(@number or @branch-number or @unnumbered = 'true')]".freeze

      def sections_cleanup(xml)
        super
        s4_clause_numbers_cleanup(xml)
      end

      def s4_clause_numbers_cleanup(xml)
        part = s4_part(xml) or return
        xml.xpath(AUTONUMBERED_CLAUSES).each do |clause|
          move_title_number_to_clause(clause, part)
        end
      end

      def s4_part(xml)
        identifier = xml.at("//bibdata/ext/structuredidentifier") or return
        identifier.at("./docnumber")&.text == S4_DOCNUMBER or return
        identifier.at("./part")&.text
      end

      def move_title_number_to_clause(clause, part)
        title = clause.at("./title")
        prefix = title_number_prefix(clause, title, part) or return
        clause["number"] = prefix[:number]
        title.children.first.content = prefix.post_match
        title.remove if title.inner_html.strip.empty?
      end

      def title_number_prefix(clause, title, part)
        title_start = title.children.first
        title_start&.text? or return
        clause.parent.name == "sections" and
          return SECTION_NUMBER_PREFIX.match(title_start.text)
        prefix = FIRST_WORD.match(title_start.text) or return
        prefix if SpecificationNumber.valid?(prefix[:number], part: part)
      end
    end
  end
end
