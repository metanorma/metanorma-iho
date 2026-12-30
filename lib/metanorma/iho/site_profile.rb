# frozen_string_literal: true

require "lutaml/model"

module Metanorma
  module Iho
    # Flavor-owned presentation profile for collection views and site
    # output. The profile is static data (themes/iho/site.yaml); every
    # nested record is a typed Lutaml model so the presenter reads named
    # fields rather than a free-form hash.
    #
    # The profile carries theme/profile references, view title templates,
    # numbering and anchor policies, link resolution policy and the kind
    # to locale-label-key mapping. Locale labels themselves live in the
    # flavor's existing i18n tables (lib/isodoc/iho/i18n-<locale>.yaml).
    class SiteProfile < Lutaml::Model::Serializable
      class Labels < Lutaml::Model::Serializable
        attribute :key, :string
        attribute :kinds, :hash, default: -> { {} }

        key_value do
          map "key", to: :key
          map "kinds", to: :kinds
        end
      end

      class ThemeRef < Lutaml::Model::Serializable
        attribute :name, :string
        attribute :profile, :string
        attribute :label_style, :string

        key_value do
          map "name", to: :name
          map "profile", to: :profile
          map "label_style", to: :label_style
        end
      end

      class ThemeProfile < Lutaml::Model::Serializable
        attribute :name, :string
        attribute :kind, :string
        attribute :version, :string
        attribute :theme, :string
        attribute :stylesheet, :string

        key_value do
          map "name", to: :name
          map "kind", to: :kind
          map "version", to: :version
          map "theme", to: :theme
          map "stylesheet", to: :stylesheet
        end
      end

      class TitleRule < Lutaml::Model::Serializable
        attribute :kind, :string
        attribute :template, :string
        attribute :dedupe_prefix, :boolean, default: true

        key_value do
          map "kind", to: :kind
          map "template", to: :template
          map "dedupe_prefix", to: :dedupe_prefix
        end
      end

      class NumberingPolicy < Lutaml::Model::Serializable
        attribute :source, :string
        attribute :metadata_keys, :string, collection: true,
                                           default: -> { [] }
        attribute :structural_fallback, :boolean, default: false

        key_value do
          map "source", to: :source
          map "metadata_keys", to: :metadata_keys
          map "structural_fallback", to: :structural_fallback
        end
      end

      class AnchorPolicy < Lutaml::Model::Serializable
        attribute :metadata_key, :string
        attribute :shared_across_variants, :boolean, default: true

        key_value do
          map "metadata_key", to: :metadata_key
          map "shared_across_variants", to: :shared_across_variants
        end
      end

      class LinkPolicy < Lutaml::Model::Serializable
        attribute :locale_variant, :boolean, default: true
        attribute :fallback, :string

        key_value do
          map "locale_variant", to: :locale_variant
          map "fallback", to: :fallback
        end
      end

      attribute :schema_version, :string
      attribute :id, :string
      attribute :outputs, :string, collection: true, default: -> { [] }
      attribute :language, :string
      attribute :locales, :string, collection: true, default: -> { [] }
      attribute :labels, Labels
      attribute :theme, ThemeRef
      attribute :profiles, ThemeProfile, collection: true,
                                         default: -> { [] }
      attribute :titles, TitleRule, collection: true, default: -> { [] }
      attribute :numbering, NumberingPolicy
      attribute :anchors, AnchorPolicy
      attribute :links, LinkPolicy

      key_value do
        map "schema_version", to: :schema_version
        map "id", to: :id
        map "outputs", to: :outputs
        map "language", to: :language
        map "locales", to: :locales
        map "labels", to: :labels
        map "theme", to: :theme
        map "profiles", to: :profiles
        map "titles", to: :titles
        map "numbering", to: :numbering
        map "anchors", to: :anchors
        map "links", to: :links
      end

      # The directory of the loaded profile file; used to resolve relative
      # references. Not serialized.
      attr_accessor :source_path

      class << self
        # The package presentation profile (data/iho/presentation/site.yaml,
        # mxg #34) is the flavor's profile home; the legacy
        # themes/iho/site.yaml is the fallback while the package migrates.
        def default_path
          package = File.join(gem_root, "data", "iho", "presentation",
                              "site.yaml")
          File.file?(package) ? package :
            File.expand_path("themes/iho/site.yaml", __dir__)
        end

        def gem_root
          File.expand_path("../../..", __dir__)
        end

        def from_file(path = default_path)
          profile = from_yaml(File.read(path, encoding: "UTF-8"))
          profile.source_path = File.expand_path(path)
          profile
        end

        def load(path = default_path)
          from_file(path)
        end
      end

      def profile(name)
        profiles.find { |item| item.name.to_s == name.to_s }
      end

      def title_rule(kind)
        titles.find { |item| item.kind.to_s == kind.to_s }
      end

      def label_key(kind)
        kinds = labels&.kinds || {}
        (kinds[kind.to_s] || kinds[kind.to_sym] || kind).to_s
      end

      def locale?(locale)
        locales.empty? || locales.include?(locale.to_s)
      end

      # Resolve a profile file reference against the gem root. Returns nil
      # for an empty reference.
      def resolve_reference(reference)
        value = reference.to_s
        return nil if value.empty?

        File.expand_path(value, self.class.gem_root)
      end
    end
  end
end
