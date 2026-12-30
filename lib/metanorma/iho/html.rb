# frozen_string_literal: true

module Metanorma
  module Iho
    # HTML rendering for IHO documents.
    module Html
      autoload :Renderer, File.expand_path("html/renderer", __dir__)

      # The flavor's full theme directory: theme.yaml, assets/ and
      # templates/. The v1 flavor package carries the bundle at
      # data/iho/outputs/theme/ (mxg #34); the legacy themes/iho/ copy is
      # the fallback while the package migrates.
      PACKAGE_THEME_DIR =
        File.expand_path("../../../data/iho/outputs/theme", __dir__).freeze
      LEGACY_THEME_DIR = File.expand_path("themes/iho", __dir__).freeze
      THEME_DIR = (File.directory?(PACKAGE_THEME_DIR) ?
        PACKAGE_THEME_DIR : LEGACY_THEME_DIR).freeze
    end
  end
end
