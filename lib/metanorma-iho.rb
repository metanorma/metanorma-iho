require "asciidoctor" unless defined? Asciidoctor::Converter
require "metanorma-generic"
require_relative "metanorma/iho/converter"
require_relative "metanorma/iho/cleanup"
require_relative "metanorma/iho/validate"
require_relative "metanorma/iho/presentation/base_convert"
require_relative "metanorma/iho/docx"
require_relative "metanorma/iho/pdf_convert"
require_relative "metanorma/iho/presentation/presentation_xml_convert"
require_relative "metanorma/iho/version"
require "metanorma-core"

if defined? Metanorma::Registry
  require_relative "metanorma/iho"
  Metanorma::Registry.instance.register(Metanorma::Iho::Processor)
end
