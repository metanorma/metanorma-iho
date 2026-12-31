require "metanorma/output"
require "metanorma-generic"
require_relative "presentation/base_convert"
require_relative "presentation/init"

module Metanorma
  module Iho
    # A {Converter} implementation that generates PDF HTML output, and a
    # document schema encapsulation of the document for validation
    class PdfConvert < Metanorma::Generic::PdfConvert
      def presentation_xml_converter
        Presentation::XMLConvert.new(language: @lang, script: @script)
      end

      def initialize(options)
        super
        @libdir = File.expand_path("../../isodoc/iho", __dir__)
      end

      def pdf_stylesheet(_docxml)
        case @doctype
        when "standard" then "iho.standard.xsl"
        else
          "iho.specification.xsl"
        end
      end

      include Presentation::BaseConvert
      include Presentation::Init
    end
  end
end
