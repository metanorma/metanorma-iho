require "metanorma/processor"

module Metanorma
  module Iho
    class Processor < Metanorma::Generic::Processor
      def configuration
        Metanorma::Iho.configuration
      end

      def output_formats
        super.merge(
          html: "html",
          doc: "docx",
          docx: "docx",
          pdf: "pdf",
        )
      end

      # Both Word formats need the fmt-* renderings in presentation XML.
      def use_presentation_xml(ext)
        return true if %i[doc docx].include?(ext)

        super
      end

      def version
        "Metanorma::Iho #{Metanorma::Iho::VERSION}"
      end

      def output(isodoc_node, inname, outname, format, options={})
        options_preprocess(options)
        case format
        when :html
          fonts = { body: options[:bodyfont], header: options[:headerfont],
                    monospace: options[:monospacefont] }.compact
          Metanorma::Core::Isodoc.create(
            :iho, presxml: false, html_engine: :document,
                  lang: options[:language] || "en",
                  script: options[:script] || "Latn",
                  fonts: fonts.empty? ? nil : fonts
          ).convert(inname, isodoc_node, nil, outname)
        when :doc, :docx
          Metanorma::Iho::Docx::Converter.new(options)
            .convert(inname, isodoc_node, nil, outname)
        when :pdf
          Metanorma::Iho::PdfConvert.new(options)
            .convert(inname, isodoc_node, nil, outname)
        when :presentation
          Metanorma::Iho::Presentation::XMLConvert.new(options)
            .convert(inname, isodoc_node, nil, outname)
        else
          super
        end
      end
    end
  end
end
