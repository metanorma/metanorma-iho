require "metanorma/presentation"
require "metanorma/generic/metadata"

module Metanorma
  module Iho
    module Presentation
      class Metadata < Metanorma::Generic::Metadata
      class << self
        include ::Metanorma::Presentation::ClassUtils
      end

      def initialize(lang, script, locale, i18n, fonts_options = {})
        super
        @tempfile_cache = []
      end

      def configuration
        Metanorma::Iho.configuration
      end

      def series(xml, _out)
        set(:series, xml.at(ns("//bibdata/series[@type = 'main']/title"))&.text)
        a = xml.at(ns("//bibdata/series[@type = 'main']/abbreviation"))
        a&.text and set(:seriesabbr, a.text)
      end

      # Selects the title element matching the document language, falling
      # back to an untagged title, then English, then the first title.
      # Trilingual bibdata can carry the same title type in several
      # languages; the document locale decides which one is rendered.
      def localized_title(xml, type)
        nodes = xml.xpath(ns("//bibdata/title[@type='#{type}']"))
        title_for_language(nodes, @lang.to_s) || untagged_title(nodes) ||
          english_title(nodes) || nodes.first
      end

      def title_for_language(nodes, lang)
        nodes.find do |node|
          node["language"].to_s.casecmp?(lang.to_s)
        end
      end

      def untagged_title(nodes)
        nodes.find { |node| node["language"].to_s.empty? }
      end

      def english_title(nodes)
        nodes.find { |node| node["language"].to_s.casecmp?("en") }
      end

      def title1(xml, type)
        localized_title(xml, "title-#{type}")&.children&.to_xml
      end

      def title(isoxml, _out)
        set(:doctitle, localized_title(isoxml, "main")&.children&.to_xml || "")
        %w(main appendix annex part supplement).each do |e|
          t = title1(isoxml, e) and set("#{e}title".to_sym, t)
        end
      end

      # The cover identity: the FIRST publisher organization's name and
      # abbreviation, with the IHO identity as the defaults so existing
      # IHO documents render unchanged.
      def publisher_identity(isoxml)
        org = isoxml.at(ns("//bibdata/contributor[role/@type = 'publisher']" \
                           "/organization"))
        name = org&.at(ns("./name"))&.text || "International Hydrographic " \
          "Organization"
        abbr = org&.at(ns("./abbreviation"))&.text || "IHO"
        set(:publisher_name, name)
        set(:publisher_abbr, abbr)
        return unless org

        # The cover templates read org_name / org_abbrev labels. Only a
        # publisher NAMED in document bibdata (WMO on S-1XX product
        # specifications) replaces them: when bibdata names no publisher,
        # the flavor's own localized labels stand, as they are the IHO
        # identity in the document language (metanorma-iho#566: S-4 is
        # published in English, French and Spanish editions).
        labels["org_name"] = name
        labels["org_abbrev"] = abbr
      end

      def images_logo_xpaths
        org = "//bibdata/contributor[role/@type = 'publisher']/organization"
        {
          logo: "#{org}/logo[@type = 'full']/image",
          logo_desc: "#{org}/logo[@type = 'desc']/image",
          logo_mark: "#{org}/logo[@type = 'mark']/image",
          logo_sign: "#{org}/logo[@type = 'sign']/image",
        }
      end

      def images(xml, out)
        super
        publisher_identity(xml)
        images_logo_xpaths.each do |k, v|
          i = xml.at(ns(v))
          set(k, i ? to_xml(i.at("./*[local-name() = 'svg']"))&.strip : nil)
          src = i&.at(ns("./emf/@src"))
          src and set("#{k}_emf".to_sym, save_dataimage(src.text))
        end
      end

      include ::Metanorma::Presentation::PresentationFunction::Utils
    end
    end
  end
end
