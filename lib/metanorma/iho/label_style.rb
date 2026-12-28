# frozen_string_literal: true

require "pubid"

module Metanorma
  module Iho
    # The LADL label style of an IHO document, declared in the flavor
    # table (lib/metanorma/iho/document.rb). Every output of a document
    # asks the flavor table for its profile; there is one answer:
    #
    # * an S-4 Part document carries its own section and specification
    #   numbers (metanorma-iho#657) and prints them as written through
    #   the S-4 label style: the IHO label style extended and superseded
    #   by s4_label_style.lml;
    # * every other IHO document follows the IHO label style
    #   (label_style.lml).
    module LabelStyle
      IHO = File.expand_path("label_style.lml", __dir__).freeze
      S4 = File.expand_path("s4_label_style.lml", __dir__).freeze

      # The S-4 label style is a composition (Metanorma::Html::
      # LabelProfile.resolve): the overlay's instances supersede the IHO
      # style's by name, everything else is inherited.
      S4_STYLE = { extends: IHO, overrides: S4 }.freeze

      # The flavor table's resolver. Defined in this module (its self is
      # the module) so the lambda is shareable and the Ractor flavor
      # table keeps the S-4 selection.
      RESOLVER = ->(document) { style_for(document) }

      class << self
        # The label-style declaration of the document: the S-4
        # composition, or the IHO profile path.
        def style_for(document)
          s4_part_document?(document) ? S4_STYLE : IHO
        end

        private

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
