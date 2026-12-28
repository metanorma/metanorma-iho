# frozen_string_literal: true

module Metanorma
  module Iho
    # IHO DOCX generation on the ISO DOCX engine: the ISO model, adapter
    # and renderers with the IHO cover, page furniture and styles.
    module Docx
      autoload :Adapter, "metanorma/iho/docx/adapter"
      autoload :BoilerplateRenderer, "metanorma/iho/docx/renderers"
      autoload :Converter, "metanorma/iho/docx/converter"
      autoload :Cover, "metanorma/iho/docx/cover"
      autoload :Layout, "metanorma/iho/docx/layout"
      autoload :PrefaceOrder, "metanorma/iho/docx/renderers"
      autoload :PrefaceRenderer, "metanorma/iho/docx/renderers"
      autoload :TocBuilder, "metanorma/iho/docx/renderers"
      autoload :AnnexRenderer, "metanorma/iho/docx/renderers"
      autoload :AdmonitionRenderer, "metanorma/iho/docx/renderers"
      autoload :FigureRenderer, "metanorma/iho/docx/renderers"
      autoload :TableRenderer, "metanorma/iho/docx/renderers"
      autoload :ImageRenderer, "metanorma/iho/docx/renderers"
      autoload :MarkedRenderer, "metanorma/iho/docx/renderers"
      autoload :PageBreakRenderer, "metanorma/iho/docx/renderers"
      autoload :Styles, "metanorma/iho/docx/styles"
    end
  end
end
