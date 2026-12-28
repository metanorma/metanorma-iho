# frozen_string_literal: true

module Metanorma
  module Iho
    module Docx
      # The statements keep every block, quotes included: the ISO cover
      # renderer reads paragraphs and tables only.
      class BoilerplateRenderer < Metanorma::Iso::Docx::BoilerplateRenderer
        BLOCKS = %i[paragraphs tables quote_blocks unordered_lists
                    ordered_lists notes].freeze
        DISPATCHED = [
          Metanorma::Document::Components::Tables::TableBlock,
          Metanorma::Document::Components::MultiParagraph::QuoteBlock,
          Metanorma::Document::Components::Lists::UnorderedList,
          Metanorma::Document::Components::Lists::OrderedList,
          Metanorma::Document::Components::Blocks::NoteBlock,
        ].freeze

        def render_statements(boilerplate, doc)
          return unless boilerplate

          %i[copyright_statement license_statement
             legal_statement].each do |kind|
            walk_statements(boilerplate.public_send(kind), doc,
                            :copyright_hdr, :copyright)
          end
        end

        def render_feedback(boilerplate, doc)
          return unless boilerplate

          walk_statements(boilerplate.feedback_statement, doc,
                          :cover_feedback, :cover_feedback)
        end

        private

        def render_body(section, doc, style_key)
          first = nil
          body_blocks(section).each do |block|
            if DISPATCHED.any? { |klass| block.is_a?(klass) }
              @render_block.call(block, doc)
            else
              para = render_paragraph(block, doc, style_key)
              first ||= para
            end
          end
          first
        end

        def body_blocks(section)
          attrs = BLOCKS.select { |a| section.class.attributes.key?(a) }
          unless ordered?(section)
            return attrs.flat_map { |a| Array(section.public_send(a)) }
          end

          blocks = []
          each_ordered_element(section, allow_filter: attrs) do |type, obj|
            blocks << obj if type == :element
          end
          blocks
        end

        # Every statement writes its lines as "<br/> line".
        def address_paragraph?(_content)
          true
        end
      end

      # The preface sections as [kind, node], in the order the presentation
      # XML shows them, the contents clause left out.
      module PrefaceOrder
        KINDS = %i[abstract foreword introduction clause
                   acknowledgements].freeze

        private

        def preface_sections(preface)
          KINDS.select { |kind| preface.class.attributes.key?(kind) }
            .flat_map { |kind| sections_of(preface, kind) }
            .reject { |kind, node| kind == :clause && toc_clause?(node) }
            .sort_by { |_, node| shown_at(node) }
        end

        def sections_of(preface, kind)
          Array(preface.public_send(kind)).compact.map { |node| [kind, node] }
        end

        def shown_at(node)
          return 0 unless node.class.attributes.key?(:displayorder)

          node.displayorder.to_i
        end
      end

      # Each preface section opens a page. A complete clause is dispatched,
      # so its heading survives (ISO walks only its children).
      class PrefaceRenderer < Metanorma::Iso::Docx::PrefaceRenderer
        include PrefaceOrder

        def render(preface, doc)
          preface_sections(preface).each do |attr, child|
            doc.page_break
            case attr
            when :foreword
              @context.with_foreword do
                render_titled_section(child, doc, :foreword)
              end
            when :clause then @walker.dispatch(child, doc)
            else
              @context.with_introduction do
                render_titled_section(child, doc, :introduction)
              end
            end
          end
        end
      end

      # The contents list stops at the document's heading level, and keeps
      # the annex and preface subclauses (ISO lists their titles only).
      class TocBuilder < Metanorma::Iso::Docx::TocBuilder
        include PrefaceOrder

        def initialize(resolver, inline_renderer, context, levels)
          super(resolver, inline_renderer, context)
          @levels = levels
        end

        private

        def add_preface_entries(entries, preface)
          preface_sections(preface).map(&:last).each do |node|
            add_clause_entries(entries, node, 1)
          end
        end

        def add_clause_entries(entries, clause, level)
          super if level <= @levels
        end

        def add_annex_entry(entries, annex)
          super
          section_children(annex).each do |sub|
            add_clause_entries(entries, sub, 2)
          end
        end

        def instr_text_run(text)
          if text == TOC_FIELD_INSTRUCTION
            text = text.sub('"1-3"', "\"1-#{@levels}\"")
          end
          super
        end
      end

      # A landscape section break already starts the next annex's page.
      class AnnexRenderer < Metanorma::Iso::Docx::Renderers::AnnexRenderer
        def around_section(_section, doc, &)
          doc.page_break unless after_section_break?(doc)
          @context.section_depth += 1
          @context.with_annex(&)
        ensure
          @context.section_depth -= 1
        end

        private

        def after_section_break?(doc)
          body = doc.model.body
          body.element_order.to_a.last&.name == "p" &&
            !body.paragraphs.last&.properties&.section_properties.nil?
        end
      end

      # Word styles carry the IHO admonition look; no ISO box paragraphs.
      class AdmonitionRenderer <
            Metanorma::Iso::Docx::Renderers::AdmonitionRenderer
        def render(admonition, doc)
          render_title(admonition, doc)
          render_body(admonition, doc)
        end
      end

      # A figure drawn in words keeps its paragraphs, and a note of several
      # blocks keeps them all (ISO writes neither).
      class FigureRenderer < Metanorma::Iso::Docx::Renderers::FigureRenderer
        include Metanorma::Iso::Docx::Renderers::NoteContent

        private

        def render_literal(figure, doc)
          super
          return unless figure.class.attributes.key?(:p)

          Array(figure.p).each { |para| @walker.dispatch(para, doc) }
        end

        def render_notes(figure, doc)
          return unless figure.class.attributes.key?(:note)

          Array(figure.note).each do |note|
            next @walker.dispatch(note, doc) unless single_note_paragraph?(note)

            para = build_paragraph(:figure_note)
            @inline_renderer.render(note, para)
            anchor_paragraph(note, para)
            doc << para
          end
        end
      end

      # iho.scss: a 2pt frame and 1pt rules.
      class TableRenderer < Metanorma::Iso::Docx::Renderers::TableRenderer
        private

        def ensure_table_borders(table_model)
          return if table_model.properties.table_borders

          frame = table_border(16)
          rule = table_border(8)
          table_model.properties.table_borders =
            Uniword::Wordprocessingml::TableBorders.new(
              top: frame, bottom: frame, left: frame, right: frame,
              inside_h: rule, inside_v: rule
            )
        end
      end

      # Images scale down to the IHO text width, narrower than ISO's.
      class ImageRenderer < Metanorma::Iso::Docx::Renderers::ImageRenderer
        private

        def scale_to_fit(emu_width, emu_height)
          width, height = super
          limit = twips_to_emu(@context.text_width)
          return [width, height] if limit.nil? || width <= limit

          [limit, (height * limit.to_f / width).to_i]
        end
      end

      # Struck or underlined text keeps the formatting nested in it: ISO
      # writes the element's own text only.
      class MarkedRenderer
        def initialize(inline, property, value)
          @inline = inline
          @property = property
          @value = value
        end

        def render(element, para)
          @inline.render_with_run_format(element, para) do |run|
            run.properties.public_send(:"#{@property}=", @value)
          end
        end
      end

      class PageBreakRenderer
        def initialize(layout, context)
          @layout = layout
          @context = context
        end

        def render(node, doc)
          @layout.page_break(doc, node.orientation)
          @context.text_width = @layout.text_width
        end
      end
    end
  end
end
