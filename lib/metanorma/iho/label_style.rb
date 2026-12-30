# frozen_string_literal: true

require "pubid"
require "yaml"

module Metanorma
  module Iho
    # The LADL label style of an IHO document, declared in the flavor
    # table (lib/metanorma/iho/document.rb) and carried by the flavor
    # package (mxg #21). Every output of a document asks the flavor table
    # for its profile; there is one answer:
    #
    # * an S-4 Part document carries its own section and specification
    #   numbers (metanorma-iho#657) and prints them as written through
    #   the S-4 label style: the IHO label style extended and superseded
    #   by s4_label_style.lml;
    # * every other IHO document follows the IHO label style
    #   (label_style.lml).
    #
    # The selection rule is package data (data/iho/ladl/selection.yaml):
    # rules are tried in order and select the named label style, else the
    # declared default. The legacy Ruby predicate remains the fallback
    # when the package data file is not present.
    module LabelStyle
      PACKAGE_LADL_DIR =
        File.expand_path("../../../data/iho/ladl", __dir__).freeze
      LEGACY_LADL_DIR = __dir__.freeze

      # The label-style profile: the package's ladl/ copy when present,
      # else the legacy lib/ source still shipped as the migration fallback.
      def self.profile_path(filename)
        package = File.join(PACKAGE_LADL_DIR, filename)
        File.file?(package) ? package : File.join(LEGACY_LADL_DIR, filename)
      end

      IHO = profile_path("label_style.lml").freeze
      S4 = profile_path("s4_label_style.lml").freeze

      # The S-4 label style is a composition (Metanorma::Html::
      # LabelProfile.resolve): the overlay's instances supersede the IHO
      # style's by name, everything else is inherited.
      S4_STYLE = { extends: IHO, overrides: S4 }.freeze

      SELECTION_PATH = File.join(PACKAGE_LADL_DIR, "selection.yaml").freeze

      def self.load_selection
        return nil unless File.file?(SELECTION_PATH)

        data = YAML.safe_load(File.read(SELECTION_PATH, encoding: "UTF-8"),
                              aliases: false)
        data.is_a?(Hash) ? data : nil
      rescue StandardError
        nil
      end

      def self.freeze_selection(value)
        case value
        when Hash
          value.each do |key, entry|
            freeze_selection(key)
            freeze_selection(entry)
          end
        when Array
          value.each { |entry| freeze_selection(entry) }
        end
        value.freeze
      end

      # The package label-style selection rule (frozen for Ractor sharing);
      # nil when absent (the legacy predicate applies).
      SELECTION = load_selection&.then { |data| freeze_selection(data) }

      # The flavor table's resolver. Defined in this module (its self is
      # the module) so the lambda is shareable and the Ractor flavor
      # table keeps the S-4 selection.
      RESOLVER = ->(document) { style_for(document) }

      class << self
        # The label-style declaration of the document: the S-4
        # composition, or the IHO profile path.
        def style_for(document)
          selected_style_name(document) == "s4" ? S4_STYLE : IHO
        end

        private

        def selected_style_name(document)
          data = SELECTION
          return legacy_style_name(document) unless data.is_a?(Hash)

          rule = Array(data["rules"]).find do |item|
            selection_rule_matches?(item, document)
          end
          style = rule.is_a?(Hash) ? rule["style"].to_s.strip : ""
          return style unless style.empty?

          default = data["default"].to_s.strip
          default.empty? ? "iho" : default
        end

        def selection_rule_matches?(rule, document)
          return false unless rule.is_a?(Hash) && document

          match = rule["match"]
          return false unless match.is_a?(Hash)

          if match.key?("docnumber")
            bibdata = document.bibdata
            return false unless bibdata &&
                                bibdata.docnumber.to_s == match["docnumber"].to_s
          end
          if match.key?("identifier_part")
            wanted = match["identifier_part"] == true
            return false unless part_identifier?(document) == wanted
          end
          true
        end

        def part_identifier?(document)
          bibdata = document && document.bibdata
          return false unless bibdata

          Array(bibdata.docidentifier).any? do |identifier|
            s4_part_identifier?(identifier.content)
          end
        end

        def legacy_style_name(document)
          s4_part_document?(document) ? "s4" : "iho"
        end

        # An S-4 Part document: S-4's document number and a part, read
        # from a document identifier ("S-4 Part B") the way Pubid::Iho
        # reads it. No document is the flavor's default.
        def s4_part_document?(document)
          return false unless document

          bibdata = document.bibdata
          return false unless bibdata.docnumber.to_s == Cleanup::S4_DOCNUMBER

          Array(bibdata.docidentifier).any? do |identifier|
            s4_part_identifier?(identifier.content)
          end
        end

        def s4_part_identifier?(identifier)
          pubid = Pubid::Iho::Identifier.parse(identifier.to_s)
          !pubid.part.to_s.empty?
        rescue Pubid::Errors::ParseError, ArgumentError
          false
        end
      end
    end
  end
end
