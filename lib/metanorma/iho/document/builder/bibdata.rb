# frozen_string_literal: true

require "liquid"
require "relaton/iho"

module Metanorma
  module Iho
    module Document
      class Builder < ::Metanorma::Document::Builder
        # The IHO bibliographic record: the Relaton IHO item built from the
        # document attributes (the generic flavor configuration supplies the
        # publisher, the identifier template, the series names and the
        # extension fields).
        class Bibdata
          B = ::Relaton::Bib
          I = ::Relaton::Iho

          DATETYPES = %w[
            published adopted accessed created implemented obsoleted confirmed
            updated corrected issued circulated unchanged received vote-started
            vote-ended announced
          ].freeze

          SERIESNAME = {
            "B" => "Bathymetric",
            "C" => "Capacity Building",
            "M" => "Miscellaneous",
            "P" => "Periodic",
            "S" => "Standards and Specifications",
          }.freeze

          # The IHO extension as the legacy semantic XML carries it: no
          # schema-version attribute.
          class Ext < ::Relaton::Iho::Ext
            def schema_version = nil
          end

          def self.build(node, converter: nil, document: nil)
            new(node, converter, document).build
          end

          def initialize(node, converter = nil, document = nil)
            @node = node
            @converter = converter
            @document = document
          end

          def build
            item = item_class.new(
              type: "standard",
              title: titles,
              docidentifier: identifiers,
              docnumber: attr("docnumber"),
              date: dates,
              contributor: contributors,
              edition: edition,
              version: version,
              language: [language],
              script: [script],
              status: status,
              copyright: copyright,
              series: series,
              source: sources,
            )
            item.ext = extension
            item.ext.schema_version = nil if
              item.ext.class.attributes.key?(:schema_version)
            item.schema_version = nil
            item
          end

          private

          # The Relaton models the record is built from; a flavor-specific
          # record (IALA) overrides them.
          def item_class
            I::ItemData
          end

          def doctype_class
            I::Doctype
          end

          def structured_identifier_class
            I::StructuredIdentifier
          end

          def comment_period_class
            I::CommentPeriod
          end

          def ext_class
            Ext
          end

          def flavor_name
            "iho"
          end

          def attr(name)
            @node.attr(name)
          end

          def configuration
            Metanorma::Iho.configuration
          end

          def language
            value = attr("language")
            value.nil? || value.empty? ? "en" : value
          end

          def script
            value = attr("script")
            value.nil? || value.empty? ? Metanorma::Utils.default_script(language) : value
          end

          # ---- titles ----

          def titles
            text = attr("title-main-#{language}") || attr("title") ||
              document_title
            return [] if text.nil? || text.empty?

            [B::Title.new(type: "main", content: text.to_s, language: language)]
          end

          def document_title
            title = @document&.title
            return title unless title.nil? || title.empty?

            header = Array(@document&.children).find do |node|
              node.is_a?(Ceradoc::CoreModel::HeaderElement) && node.document_title?
            end
            header&.title
          end

          # The top-level URIs the record carries (the IHO/IALA :urn:
          # document attribute is the record's urn URI).
          def sources
            urn = attr("urn")
            return [] if urn.nil? || urn.empty?

            [B::Uri.new(type: "urn", content: urn.to_s)]
          end

          # ---- identifiers ----

          # A document carrying structured identifier parts (Part, Annex,
          # Appendix, Supplement) appends them to its primary identifier and
          # keeps the bare identifier as the parent document's, as the legacy
          # semantic-XML cleanup did (Cleanup#bibdata_docidentifier_i18n).
          ID_LABELS = {
            "appendix-id" => "Appendix",
            "partnumber" => "Part",
            "annex-id" => "Annex",
            "supplement-id" => "Suppl",
          }.freeze

          def identifiers
            id = B::Docidentifier.new(type: identifier_type,
                                      content: primary_identifier,
                                      primary: true)
            parts = identifier_parts
            return [id] if parts.empty?

            parent = B::Docidentifier.new(
              type: "#{identifier_type}-parent-document",
              content: id.content,
            )
            id.content = "#{id.content} #{parts.join(' ')}"
            [id, parent]
          end

          def identifier_parts
            ID_LABELS.filter_map do |field, label|
              value = attr(field)
              next if value.nil? || value.to_s.empty?

              "#{label} #{value}"
            end
          end

          def identifier_type
            attr("publisher_abbr") || attr("publisher") || organization_short
          end

          def primary_identifier
            explicit = attr("docidentifier")
            return explicit.to_s unless explicit.nil? || explicit.empty?

            template = configuration.docid_template ||
              "{{ agency }} {{ docnumeric }}"
            Liquid::Template.parse(template).render(identifier_vars).strip
          end

          def identifier_vars
            {
              "docnumeric" => blank_to_nil(attr("docnumber")),
              "seriesabbr" => blank_to_nil(attr("series")),
              "stageabbr" => blank_to_nil(stage_abbreviation),
              "agency" => organization_short,
            }
          end

          def blank_to_nil(value)
            value.nil? || value.to_s.empty? ? nil : value
          end

          # ---- dates ----

          def dates
            list = DATETYPES.filter_map do |type|
              value = attr("#{type}-date")
              B::Date.new(type: type, at: value) if value
            end
            @node.attributes.each_key do |name|
              next unless name == "date" || /\Adate_\d+\z/.match?(name)

              type, value = attr(name).to_s.split(/ /, 2)
              list << B::Date.new(type: type, at: value) if type
            end
            list << B::Date.new(type: "updated", at: attr("revdate")) if attr("revdate")
            list
          end

          # ---- contributors ----

          def contributors
            list = [contributor("author", organization: publisher_organization)]
            committee = committee_contributor
            list << committee if committee
            list << contributor("publisher", organization: publisher_organization)
            list
          end

          def committee_contributor
            subdivisions = committee_subdivisions
            return if subdivisions.empty?

            org = B::Organization.new(
              name: [B::TypedLocalizedString.new(content: organization_long)],
              subdivision: subdivisions,
            )
            contributor("author", organization: org, description: "committee")
          end

          def committee_subdivisions
            Array(configuration.committee_types).flat_map do |type|
              subdivisions_of(type)
            end
          end

          def subdivisions_of(type)
            values = []
            index = 1
            loop do
              suffix = index == 1 ? "" : "_#{index}"
              value = attr("#{type}#{suffix}")
              break if value.nil?

              values << B::Subdivision.new(
                type: type.tr("-", " ").capitalize,
                name: [B::TypedLocalizedString.new(content: value.to_s)],
              )
              index += 1
            end
            values
          end

          def contributor(role, organization:, description: nil)
            B::Contributor.new(
              role: [B::Contributor::Role.new(
                type: role,
                description: description ? [B::LocalizedMarkedUpString.new(content: description)] : [],
              )],
              organization: organization,
            )
          end

          def publisher_organization
            attrs = {
              name: [B::TypedLocalizedString.new(content: organization_long)],
              abbreviation: B::LocalizedString.new(content: organization_short),
            }
            if (logo = publisher_logo)
              attrs[:logo] = [logo]
            end
            B::Organization.new(**attrs)
          end

          # The flavor's publisher logo asset, when its configuration names
          # one (IALA does; IHO does not).
          def publisher_logo_path
            nil
          end

          def publisher_logo
            path = publisher_logo_path.to_s
            return nil if path.empty?

            image = ::Metanorma::Document::Relaton::LogoImage.new(
              src: path,
              mimetype: "image/svg+xml",
              inline_svg: ::Metanorma::Document::Builder::SvgImages
                .inline_content(path, attr("docdir") || Dir.pwd),
            )
            B::Logo.new(image: image)
          end

          def organization_long
            explicit = attr("publisher")
            return explicit.to_s unless explicit.nil? || explicit.empty?

            configuration.organization_name_long.to_s
          end

          def organization_short
            explicit = attr("publisher_abbr")
            return explicit.to_s unless explicit.nil? || explicit.empty?

            configuration.organization_name_short.to_s
          end

          # ---- edition, version, status, copyright, series ----

          def edition
            value = attr("edition")
            value && !value.empty? ? B::Edition.new(content: value) : nil
          end

          def version
            value = attr("version")
            value.nil? || value.empty? ? nil : B::Version.new(content: value)
          end

          def status
            stage, abbr = normalized_stage
            substage = attr("docsubstage") || attr("substage")
            B::Status.new(
              stage: B::Status::Stage.new(content: stage, abbreviation: abbr),
              substage: substage ? B::Status::Stage.new(content: substage) : nil,
              iteration: attr("iteration"),
            )
          end

          def normalized_stage
            value = attr("status") || attr("docstage") ||
              configuration.default_stage || "published"
            stage, abbr = Metanorma::Iho::M3Stages.normalize(value)
            [stage, attr("docstage-abbrev") || abbr]
          end

          def stage_abbreviation
            short = attr("docstage-abbrev")
            return short unless short.nil? || short.empty?

            abbreviations = configuration.stage_abbreviations
            return nil unless abbreviations.respond_to?(:[])

            abbreviations[attr("status") || attr("docstage") ||
              configuration.default_stage]
          end

          def copyright
            from = (attr("copyright-year") || Date.today.year).to_s
            [
              B::Copyright.new(
                from: from,
                owner: [B::ContributionInfo.new(organization: publisher_organization)],
              ),
            ]
          end

          def series
            value = attr("series")
            return [] if value.nil? || value.empty?

            [
              B::Series.new(
                type: "main",
                title: [B::Title.new(content: SERIESNAME[value.to_s] || "N/A")],
                abbreviation: B::LocalizedString.new(content: value.to_s),
              ),
            ]
          end

          # ---- extension ----

          def extension
            attrs = {
              doctype: doctype_class.new(content: doctype),
              flavor: flavor_name,
              structuredidentifier: [structured_identifier],
            }
            if (period = comment_period) && ext_class.attributes.key?(:commentperiod)
              attrs[:commentperiod] = period
            end
            ext_class.new(**attrs)
          end

          def doctype
            value = attr("doctype")&.gsub(/\s+/, "-")&.downcase
            values = Array(configuration.doctypes).map(&:to_s)
            return value if !value.nil? && !value.empty? && values.include?(value)

            configuration.default_doctype || "standard"
          end

          def structured_identifier
            attrs = { docnumber: attr("docnumber") }
            klass = structured_identifier_class
            if klass.attributes.key?(:part)
              attrs.merge!(
                part: attr("partnumber"),
                appendixid: attr("appendix-id"),
                annexid: attr("annex-id"),
                supplementid: attr("supplement-id"),
              )
            end
            klass.new(**attrs)
          end

          def comment_period
            from = attr("comment-from")
            return if from.nil? || from.empty?

            comment_period_class.new(from: from, to: attr("comment-to"))
          end
        end
      end
    end
  end
end
