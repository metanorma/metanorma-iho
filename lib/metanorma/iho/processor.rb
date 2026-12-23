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
          doc: "doc",
          docx: "docx",
          pdf: "pdf",
        )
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
        when :doc
          IsoDoc::Iho::WordConvert.new(options)
            .convert(inname, isodoc_node, nil, outname)
        when :docx
          require "metanorma/docx"
          Metanorma::Docx.convert(isodoc_node || inname, outname)
        when :pdf
          IsoDoc::Iho::PdfConvert.new(options)
            .convert(inname, isodoc_node, nil, outname)
        when :presentation
          IsoDoc::Iho::PresentationXMLConvert.new(options)
            .convert(inname, isodoc_node, nil, outname)
        else
          super
        end
      end
    end
  end
end
