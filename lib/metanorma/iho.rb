require "metanorma-core"
require "metanorma/iho/document"
require "metanorma-generic"
require "metanorma/iho/processor"

module Metanorma
  module Iho
    autoload :Amendment, "metanorma/iho/amendment"
    autoload :CitationStyle, "metanorma/iho/citation_style"
    autoload :LocaleLabels, "metanorma/iho/locale_labels"
    autoload :M3Stages, "metanorma/iho/m3_stages"
    autoload :SiteProfile, "metanorma/iho/site_profile"
    autoload :ViewPresentation, "metanorma/iho/view_presentation"
    autoload :ViewPresenter, "metanorma/iho/view_presenter"

    class Configuration < Metanorma::Generic::Configuration
      def initialize(*args)
        super
      end
    end

    class << self
      extend Forwardable

      # The flavor configuration lives on the current Ractor's Context, not
      # in a module ivar, so a worker Ractor never reads main-Ractor state.
      def configuration
        configs = Metanorma::Context.current.fetch(:flavor_configurations) { {} }
        configs[self] ||= Configuration.new
      end

      def configuration=(config)
        configs = Metanorma::Context.current.fetch(:flavor_configurations) { {} }
        configs[self] = config
      end

      Configuration::CONFIG_ATTRS.each do |attr_name|
        def_delegator :configuration, attr_name
      end

      def configure
        yield(configuration)
      end
    end

    configure {}
    autoload :Document, "metanorma/iho/document"
  end
end
Metanorma::Registry.instance.register(Metanorma::Iho::Processor)

# Registry styling: the flavor owns its index theme, registered
# programmatically with the metanorma-document theme system.
begin
  require "metanorma/html"
  Metanorma::Html::Theme.register_themes_dir(
    File.expand_path("iho/themes", __dir__),
  )
rescue LoadError
  # metanorma-document unavailable; registry styling inert
end
