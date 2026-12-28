# frozen_string_literal: true

module Metanorma
  module Iho
    module Docx
      # The :doc and :docx outputs: a .docx file from presentation XML.
      class Converter
        def initialize(options = {})
          @options = options
        end

        def convert(input, xml = nil, _debug = nil, output = nil)
          # Loading the ISO models at boot changes Relaton bibdata parsing.
          require_relative "adapter"
          path = output || input.sub(/(?:\.presentation)?\.xml\z/i, "")
          Adapter.new(@options).convert(xml || input, path)
        end
      end
    end
  end
end
