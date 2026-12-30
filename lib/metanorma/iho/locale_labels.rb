# frozen_string_literal: true

require "yaml"

module Metanorma
  module Iho
    # Reads the flavor's locale label tables (the same i18n YAML data the
    # document renderers use: lib/isodoc/iho/i18n-<locale>.yaml). Missing
    # keys and unknown locales fall back to English so every view has a
    # complete label vocabulary without duplicating strings in code.
    module LocaleLabels
      # The flavor package's i18n locale tables (data/iho/i18n, mxg #21),
      # with the legacy lib/isodoc/iho tables as the migration fallback.
      PACKAGE_I18N_DIR =
        File.expand_path("../../../data/iho/i18n", __dir__).freeze
      LEGACY_I18N_DIR = File.expand_path("../../isodoc/iho", __dir__).freeze
      I18N_DIR = File.directory?(PACKAGE_I18N_DIR) ?
        PACKAGE_I18N_DIR : LEGACY_I18N_DIR

      module_function

      def available_locales
        Dir.glob(File.join(I18N_DIR, "i18n-*.yaml"))
          .map { |path| File.basename(path, ".yaml").delete_prefix("i18n-") }
          .sort
      end

      def table_path(locale)
        File.join(I18N_DIR, "i18n-#{normalize_locale(locale)}.yaml")
      end

      def normalize_locale(locale)
        value = locale.to_s.tr("_", "-")
        base = value.split("-", 2).first.to_s.downcase
        base.empty? ? "en" : base
      end

      # The full merged label table for a locale, with English filling any
      # missing keys.
      def labels(locale)
        english = load_table("en")
        return english if normalize_locale(locale) == "en"

        deep_merge(english, load_table(locale))
      end

      # The view label vocabulary for a locale (the profile's labels key).
      def view_labels(locale, key: "view_labels")
        labels(locale)[key.to_s] || {}
      end

      # One view label for a locale; nil when absent.
      def label(locale, key, group: "view_labels")
        view_labels(locale, key: group)[key.to_s]
      end

      def load_table(locale)
        path = table_path(locale)
        return {} unless File.file?(path)

        data = YAML.safe_load(File.read(path, encoding: "UTF-8"),
                              aliases: false)
        data.is_a?(Hash) ? data : {}
      end

      def deep_merge(base, override)
        result = base.dup
        override.each do |key, value|
          result[key] =
            if result[key].is_a?(Hash) && value.is_a?(Hash)
              deep_merge(result[key], value)
            else
              value
            end
        end
        result
      end
    end
  end
end
