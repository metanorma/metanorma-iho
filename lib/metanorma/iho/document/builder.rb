# frozen_string_literal: true

require "liquid"
require "metanorma/standoc"
require_relative "../specification_number"

module Metanorma
  module Iho
    module Document
      # The IHO document builder over the Standoc document vocabulary: the
      # IHO bibliographic record (Relaton IHO), the IHO boilerplate, and the
      # IHO front matter conventions — the preamble before the first section
      # is the foreword, and a foreword or introduction section belongs to the
      # preface.
      class Builder < ::Metanorma::Document::Builder
        S = ::Metanorma::Standoc::Document::Sections

        autoload :Bibdata, "#{__dir__}/builder/bibdata"

        private

        # The bibliographic record with the IHO publisher organization.
        def bibliography_data(document)
          raise ArgumentError,
                "The IHO document model needs the flavor converter" unless @converter

          Bibdata.build(@node, converter: @converter, document: document)
        end

        # ---- S-4 authored numbers ----------------------------------------

        # S-4 Part documents assign their own section and specification
        # numbers (metanorma-iho#657): the legacy semantic-XML cleanup
        # (Cleanup#s4_clause_numbers_cleanup) moved the authored number from
        # the clause title into the clause's number attribute, where the
        # numbering and the label style read it. Do the same on the model.
        S4_DOCNUMBER = "4".freeze

        SECTION_NUMBER_PREFIX = /
          \A(?:Section|Sección)[[:space:]]+
          (?<number>\d00)
          [[:space:]]*[-–—][[:space:]]*
        /x

        FIRST_WORD = /\A(?<number>\S+)(?:[[:space:]]+|\z)/

        def section_model(node, at, parent)
          section = super
          move_s4_title_number_to_clause(section, node, parent)
          section
        end

        def move_s4_title_number_to_clause(section, node, parent)
          part = s4_part or return
          prefix = s4_title_number_prefix(node, parent, part) or return
          section.number = prefix[:number]
          strip_s4_title_prefix(section, prefix[:length])
        end

        def s4_part
          return nil unless @node&.attr("docnumber").to_s == S4_DOCNUMBER

          part = @node.attr("partnumber").to_s
          part.empty? ? nil : part
        end

        def s4_title_number_prefix(node, parent, part)
          title = node.title.to_s
          if parent.nil?
            match = SECTION_NUMBER_PREFIX.match(title) or return nil
            { number: match[:number], length: match[0].length }
          else
            match = FIRST_WORD.match(title) or return nil
            word = match[:number]
            return nil unless SpecificationNumber.valid?(word, part: part)

            { number: word, length: match[0].length }
          end
        end

        def strip_s4_title_prefix(section, length)
          title = section.title or return
          remaining = length
          updated = Array(title.text).each_with_object([]) do |run, out|
            text = run.to_s
            if remaining.positive?
              if text.length <= remaining
                remaining -= text.length
                next
              end
              text = text[remaining..]
              remaining = 0
            end
            out << text
          end
          if updated.all? { |run| run.strip.empty? } &&
              ordered_elements(title).empty?
            section.title = nil
          else
            title.text = updated
          end
        end

        # ---- body and front matter ---------------------------------------

        def build_body(root, body)
          root.sections.clause ||= []
          blocks = Array(body).reject do |node|
            comment?(node) || document_title?(node)
          end.flat_map do |node|
            node.is_a?(CORE::PreambleElement) ? Array(node.children) : [node]
          end
          # The source adapter hoists the bibliography ahead of the document
          # header; the preamble still ends at the first section.
          bibliographies, flow = blocks.partition do |node|
            node.is_a?(CORE::Bibliography)
          end
          leading, sections = split_leading(flow)
          add_foreword(root, leading) unless leading.empty?
          body_nodes = []
          sections.each_with_index do |node, index|
            at = "document/#{index}"
            case front_section_type(node)
            when :foreword
              add_preface_section(root, "foreword", S::Foreword, node, at)
            when :introduction
              add_preface_section(root, "introduction", S::Introduction, node, at)
            when :preface
              add_preface_section(root, "clause", S::ContentSection, node, at)
            else
              if annex_section?(node)
                add_annex(root, node, at)
              else
                body_nodes << node
              end
            end
          end
          populate_sections(root.sections, body_nodes, "document") unless body_nodes.empty?
          bibliographies.each { |node| add_references(root, node) }
          root
        end

        # A level-1 section authored with the `appendix` style is an annex
        # (a child of the document, not of the sections).
        def annex_section?(node)
          node.is_a?(CORE::SectionElement) && node.level.to_i == 1 &&
            section_attribute(node, "style") == "appendix"
        end

        def add_annex(root, node, path)
          annex = S::AnnexSection.new(
            id: "_#{Metanorma::Utils.random_uuid}",
            obligation: section_attribute(node, "obligation") || "normative",
          )
          anchor = authored_anchor(node)
          annex.anchor = anchor if anchor
          annex.title = title_model(node)
          add_annex_children(annex, node, path)
          append(root, "annex", annex)
        end

        def add_annex_children(annex, node, path)
          Array(node.children).each_with_index do |child, index|
            next if comment?(child)

            at = "#{path}/#{index}"
            if child.is_a?(CORE::SectionElement)
              append(annex, "clause", annex_section(child, at))
            elsif child.is_a?(CORE::Bibliography)
              add_annex_references(annex, child)
            else
              block(annex, child, at)
            end
          end
        end

        def annex_section(node, path)
          clause = S::AnnexSection.new(
            id: "_#{Metanorma::Utils.random_uuid}",
            obligation: section_attribute(node, "obligation") || "normative",
          )
          anchor = authored_anchor(node)
          clause.anchor = anchor if anchor
          clause.title = title_model(node)
          add_annex_children(clause, node, path)
          clause
        end

        def add_annex_references(annex, node)
          references = S::StandardReferencesSection.new(
            id: "_#{Metanorma::Utils.random_uuid}",
            obligation: "informative",
            normative: normative_references?(node),
          )
          title = title_text(node.title.to_s)
          references.title = plain_title(title) unless title.empty?
          references.references = Array(node.entries).map do |entry|
            track_refid(entry.anchor_name)
            references_bibliography.resolve(entry)
          end
          append(annex, "references", references)
        end

        # The references section as the IHO semantic XML carries it: a
        # `<references>` child of the sections (there is no `<bibliography>`
        # container), its entries resolved to Relaton items.
        def add_references(root, node)
          references = S::StandardReferencesSection.new(
            id: "_#{Metanorma::Utils.random_uuid}",
            obligation: "informative",
            normative: normative_references?(node),
          )
          anchor = authored_anchor(node)
          references.anchor = anchor if anchor
          title = title_text(node.title.to_s)
          references.title = plain_title(title) unless title.empty?
          references.references = Array(node.entries).map do |entry|
            track_refid(entry.anchor_name)
            references_bibliography.resolve(entry)
          end
          append(root.sections, "references", references)
        end

        def references_bibliography
          @references_bibliography ||=
            ::Metanorma::Document::Builder::Bibliography.new(@converter, @node)
        end

        # A bibliography is normative when its title is one of the flavor's
        # normative-references titles (`References`), or its declared clause
        # type says so.
        def normative_references?(node)
          titles = Array(::Metanorma::Iho.configuration.normref_titles)
            .map { |title| title.to_s.strip.downcase }
          return true if titles.include?(node.title.to_s.strip.downcase)

          document_clause_type(node)&.type == "normative-references"
        end

        # The document preamble (the blocks before the first section) is
        # the foreword; a header or a bibliography ends it.
        def split_leading(blocks)
          index = blocks.index do |node|
            node.is_a?(CORE::SectionElement) ||
              node.is_a?(CORE::HeaderElement) ||
              node.is_a?(CORE::Bibliography)
          end
          return [blocks, []] if index.nil?
          return [[], blocks] if index.zero?

          [blocks[0...index], blocks[index..]]
        end

        def document_title?(node)
          node.is_a?(CORE::HeaderElement) && node.document_title?
        end

        # The preface kind a top-level section declares: the authored
        # `preface` role, or the section type of its title.
        def front_section_type(node)
          return unless node.is_a?(CORE::SectionElement)

          role = section_attribute(node, "role").to_s.split(/\s+/)
          style = section_attribute(node, "style").to_s
          return :preface if role.include?("preface") || style == "preface"

          type = document_clause_type(node)&.type
          return :foreword if type == "foreword"
          return :introduction if type == "introduction"

          nil
        end

        # A section's authored attribute: the typed element attribute when
        # the source carries one, or the section's metadata list (where the
        # source adapter places the block-header attribute list).
        def section_attribute(node, name)
          value = node.attr(name)
          return value.to_s unless value.nil?
          return unless node.is_a?(CORE::SectionElement)

          entry = Array(node.attributes&.entries).find do |item|
            item.key.to_s == name.to_s
          end
          entry&.value&.to_s
        end

        def document_clause_type(node)
          title = node.title.to_s
          return if title.empty?

          heading = section_attribute(node, "heading")
          unless heading.nil? || heading.strip.empty?
            types = ::Metanorma::Document::ClauseTypes.default
            declared = types.entry_for_type(heading)
            return declared if declared

            named = types.type_for(heading, language: document_language)
            return named if named

            return nil
          end

          ::Metanorma::Document::ClauseTypes.default.type_for(
            title, language: document_language
          )
        end

        def add_foreword(root, nodes)
          foreword = S::Foreword.new(
            id: "_#{Metanorma::Utils.random_uuid}",
            obligation: "informative",
          )
          label = document_label("foreword", document_language) || "Foreword"
          foreword.title = plain_title(label)
          Array(nodes).each_with_index do |node, index|
            block(foreword, node, "document/foreword/#{index}")
          end
          append_preface(root, "foreword", foreword)
        end

        def add_preface_section(root, element, klass, node, path)
          section = preface_section(klass, node, path)
          append_preface(root, element, section)
        end

        # The preface holds one foreword / introduction: a second one, or
        # an authored `[.preface]` clause, joins it as a clause child.
        def append_preface(root, element, section)
          if element != "clause" && root.preface&.public_send(element).nil?
            root.preface ||= S::Preface.new
            append(root.preface, element, section)
          else
            root.preface ||= S::Preface.new
            append(root.preface, "clause", section)
          end
        end

        def preface_section(klass, node, path)
          section = klass.new(
            id: "_#{Metanorma::Utils.random_uuid}",
            obligation: "informative",
          )
          anchor = authored_anchor(node)
          section.anchor = anchor if anchor
          type = section_attribute(node, "type")
          section.type = type unless type.to_s.empty?
          section.title = title_model(node)
          add_content_children(section, node, path)
          section
        end

        def add_content_children(section, node, path)
          Array(node.children).each_with_index do |child, index|
            next if comment?(child)

            at = "#{path}/#{index}"
            if child.is_a?(CORE::SectionElement)
              append(section, "clause",
                     preface_section(S::ContentSection, child, at))
            elsif child.is_a?(CORE::Bibliography)
              bibliography(child, at)
            else
              block(section, child, at)
            end
          end
        end

        def title_model(node)
          title = C::Inline::TitleWithAnnotationElement.new(
            id: "_#{Metanorma::Utils.random_uuid}",
          )
          title_children = Array(node.title_children)
          if title_children.empty?
            text = title_text(node.title.to_s)
            append(title, "#text", text) unless text.empty?
          else
            inline_content(title, node, "document/title",
                           children: title_children)
          end
          title
        end

        def plain_title(text)
          title = C::Inline::TitleWithAnnotationElement.new(
            id: "_#{Metanorma::Utils.random_uuid}",
          )
          append(title, "#text", text) unless text.to_s.empty?
          title
        end

        def document_language
          @node&.attr("language")
        end

        # ---- boilerplate -------------------------------------------------

        # The flavor's boilerplate template (the document language's file),
        # Liquid-expanded from the bibliographic record, parsed by the
        # document builder's own source front end and built into the
        # boilerplate model.
        def boilerplate_for(root)
          built_in = boilerplate_core(boilerplate_template_path, root)
          authority = boilerplate_core(boilerplate_authority_path, root)
          boilerplate_model(built_in, authority)
        end

        def boilerplate_core(path, root)
          return nil if path.nil?

          rendered = Liquid::Template.parse(
            File.read(path, encoding: "UTF-8"),
          ).render(boilerplate_template_vars(root))
          ::Metanorma::Document::Builder::Source.parse(
            rendered, format: :asciidoc, resolve_includes: false,
          )
        end

        # The document's `boilerplate-authority` override (a document
        # attribute, e.g. from a taste's copyright-notice setting): its
        # statements replace the matching flavor statements, and its new
        # statements are appended.
        def boilerplate_authority_path
          value = @node&.attr("boilerplate-authority").to_s.strip
          return nil if value.empty?

          path = value.start_with?("/") ? value : File.expand_path(value)
          File.file?(path) ? path : nil
        end

        def boilerplate_template_path
          configured = ::Metanorma::Iho.configuration.boilerplate
          path = case configured
                 when Hash
                   lang = document_language.to_s
                   configured[lang] || configured[lang[0, 2]] ||
                     configured["en"]
                 else
                   configured
                 end
          path = File.expand_path("../boilerplate.adoc", __dir__) if
            path.nil? || path.empty?
          File.file?(path) ? path : nil
        end

        def boilerplate_template_vars(root)
          {
            "docyear" => boilerplate_docyear(root),
            "blank" => "",
          }
        end

        def boilerplate_docyear(root)
          copyright = Array(root.bibdata&.copyright).first
          copyright&.from.to_s
        end

        def boilerplate_model(built_in, authority)
          boilerplate = ::Metanorma::Standoc::Document::Boilerplate.new
          built_in_statements = boilerplate_statements(built_in)
          authority_statements = boilerplate_statements(authority)
          names = (built_in_statements.keys + authority_statements.keys).uniq
          index = 0
          names.each do |name|
            nodes = authority_statements[name].to_a
            nodes = built_in_statements[name].to_a if nodes.empty?
            nodes.each do |node|
              append(boilerplate, name,
                     boilerplate_statement(
                       node, "document/boilerplate/#{index}"
                     ))
              index += 1
            end
          end
          boilerplate
        end

        def boilerplate_statements(core)
          return {} unless core

          Array(core.children).each_with_object({}) do |node, result|
            next unless node.is_a?(CORE::SectionElement)

            element = node.title.to_s.strip
            attr_name = element.tr("-", "_").to_sym
            unless ::Metanorma::Standoc::Document::Boilerplate.attributes.key?(attr_name)
              next
            end

            (result[element] ||= []) << node
          end
        end

        def boilerplate_statement(node, path)
          statement = S::ContentSection.new
          Array(node.children).each_with_index do |child, index|
            if child.is_a?(CORE::SectionElement)
              append(statement, "clause",
                     boilerplate_clause(child, "#{path}/#{index}"))
            elsif child.is_a?(CORE::ParagraphBlock)
              append(statement, "p",
                     boilerplate_paragraph(child, "#{path}/#{index}"))
            else
              block(statement, child, "#{path}/#{index}")
            end
          end
          statement
        end

        def boilerplate_clause(node, path)
          clause = S::ContentSection.new(
            id: "_#{Metanorma::Utils.random_uuid}",
            obligation: "normative", inline_header: false,
          )
          anchor = node.id.to_s
          clause.anchor = anchor unless anchor.empty?
          title = node.title.to_s.strip
          title = "" if title == "{blank}"
          clause.title = plain_title(title) unless title.empty?
          Array(node.children).each_with_index do |child, index|
            if child.is_a?(CORE::ParagraphBlock)
              append(clause, "p",
                     boilerplate_paragraph(child, "#{path}/#{index}"))
            else
              block(clause, child, "#{path}/#{index}")
            end
          end
          clause
        end

        def boilerplate_paragraph(node, path)
          paragraph = C::Paragraphs::ParagraphBlock.new(
            id: "_#{Metanorma::Utils.random_uuid}",
          )
          anchor = node.id.to_s
          paragraph.anchor = anchor unless anchor.empty?
          align = node.attr("align")
          paragraph.alignment = align unless align.to_s.empty?
          inline_content(paragraph, node, path)
          paragraph
        end
      end
    end
  end
end
