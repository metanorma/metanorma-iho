# frozen_string_literal: true

module Metanorma
  module Iho
    # HTML rendering for IHO documents.
    module Html
      autoload :Renderer, File.expand_path("html/renderer", __dir__)

      # The flavor's full theme directory: theme.yaml, assets/ and
      # templates/ under themes/iho/. Registration of the directory with
      # the metanorma-document theme system happens in metanorma/iho.rb.
      THEME_DIR = File.expand_path("themes/iho", __dir__).freeze
    end
  end
end
