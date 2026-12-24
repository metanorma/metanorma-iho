# frozen_string_literal: true

require "pubid"

module Metanorma
  module Iho
    module SpecificationNumber
      class << self
        def valid?(text, part: nil)
          return false if text.to_s.empty?

          number_part = part_of(text)
          part ? number_part == part : !number_part.nil?
        end

        private

        def part_of(text)
          identifier = Pubid::Iho::Identifier.parse("IHO S-4 #{text}")
          identifier.part.to_s if identifier.spec && identifier.part
        rescue Pubid::Errors::ParseError, ArgumentError
          nil
        end
      end
    end
  end
end
