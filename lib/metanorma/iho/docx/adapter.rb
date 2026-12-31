# frozen_string_literal: true

require "metanorma/iso/docx"
require "metanorma/iso/document"
require_relative "../presentation/init"
require_relative "cover"
require_relative "layout"
require_relative "renderers"
require_relative "styles"

module Metanorma
  module Iho
    module Docx
      # ISO's model, walker and block renderers with the IHO cover, page
      # furniture and styles; no ISO template, middle title or custom parts.
      class Adapter < Metanorma::Iso::Docx::Adapter
        # The compiler runs :doc and :docx on separate threads, and both
        # write the same file.
        SAVE_LOCK = Mutex.new

        # Not <link>: ISO renders that one from the source element.
        REFERENCES = %w[xref eref].freeze

        def initialize(options = {})
          super(style_mapping_config: File.join(__dir__, "style_mapping.yml"))
          @options = options
        end

        def convert(input, output)
          path = File.expand_path(output.to_s.sub(/(?:\.docx?)?\z/i, ".docx"))
          xml = read_xml(input)
          SAVE_LOCK.synchronize do
            prepare(xml, path)
            super(xml, path)
          end
        end

        private

        def read_xml(input)
          xml = input.to_s
          xml = File.read(xml, encoding: "UTF-8") unless
            xml.lstrip.start_with?("<")
          drop_presented_references(xml)
        end

        # Presentation XML writes each reference as written and again as
        # <semx> rendered. ISO leaves the first one in, which prints a
        # reference with its own text twice.
        def drop_presented_references(xml)
          document = Nokogiri::XML(xml, &:huge)
          document.xpath("//*[local-name() = 'semx'][@source]").each do |semx|
            next unless REFERENCES.include?(semx["element"])

            semx.parent.element_children.each do |twin|
              twin.unlink if twin.name == semx["element"] &&
                [twin["id"], twin["semx-id"]].include?(semx["source"])
            end
          end
          document.to_xml
        end

        def prepare(xml, output)
          # IsoDoc fills missing options with its own default fonts.
          # The host owns the logo tempfiles, so keep it until saved.
          @host = Metanorma::Iho::Presentation::XrefHost.new(@options.dup)
          source, = @host.convert_init(xml, output, true)
          metadata = @host.info(source, nil)
          @layout = Layout.new(metadata, @host.labels)
          @cover = Cover.new(metadata, @host.labels)
          @toc_levels = toc_levels(source)
        end

        def toc_levels(source)
          node = source.at("//*[local-name() = 'presentation-metadata']" \
                           "/*[local-name() = 'doc-toc-heading-levels']")
          node ? node.text.to_i : 2
        end

        def create_document
          doc = Uniword::Builder::DocumentBuilder.new
          Styles.new(@options).apply(doc.model.styles_configuration)
          numbering = doc.model.numbering_configuration
          @style_mapping.numbering[:dash_list] = numbering.default_bullet_num_id
          @style_mapping.numbering[:decimal_list] =
            numbering.default_decimal_num_id
          doc
        end

        def build_top_level_renderers
          super
          @boilerplate_renderer =
            BoilerplateRenderer.new(@resolver, @inline_renderer) do |block, doc|
              dispatch(block, doc)
            end
          @toc_builder =
            TocBuilder.new(@resolver, @inline_renderer, @context, @toc_levels)
          register_marked_text
        end

        # The inline renderer offers no reader for its registry.
        def register_marked_text
          registry = @inline_renderer.instance_variable_get(:@registry)
          text = Metanorma::Document::Components::TextElements
          {
            text::StrikeElement =>
              [:strike, Uniword::Properties::Strike.new(value: true)],
            text::UnderlineElement =>
              [:underline,
               Uniword::Properties::Underline.new(value: "single")],
          }.each do |model, mark|
            registry.register(model, MarkedRenderer.new(@inline_renderer, *mark))
          end
        end

        def build_internal_renderers
          super
          @image_renderer = new_renderer(ImageRenderer)
        end

        def build_zone_renderers
          super
          @preface_renderer = new_renderer(PrefaceRenderer)
        end

        def register_block_renderers(registry)
          super
          {
            Metanorma::Document::Components::Tables::TableBlock =>
              TableRenderer,
            Metanorma::Document::Components::MultiParagraph::AdmonitionBlock =>
              AdmonitionRenderer,
          }.each do |model, renderer|
            registry.register(model, new_renderer(renderer))
          end
        end

        def register_figure(registry)
          registry.register(
            Metanorma::Document::Components::AncillaryBlocks::FigureBlock,
            new_renderer(FigureRenderer,
                         image_renderer: @image_renderer.method(:call)),
          )
        end

        def register_section_renderers(registry)
          super
          registry.register(Metanorma::Iso::Document::Sections::IsoAnnexSection,
                            new_renderer(AnnexRenderer))
        end

        def register_special_renderers(registry)
          super
          registry.register(
            Metanorma::Document::Components::EmptyElements::PageBreakElement,
            PageBreakRenderer.new(@layout, @context),
          )
        end

        def visit_root(model, doc)
          @context.text_width = Layout::TEXT_WIDTH
          comments = model.annotation_container
          @comment_renderer.render(comments, doc) if comments
          render_cover(model.boilerplate, doc)
          render_front(model, doc)
          render_body(model, doc)
          @layout.body(doc)
        end

        def render_cover(boilerplate, doc)
          @cover.render(doc) do |cell|
            @boilerplate_renderer.render_feedback(boilerplate, cell)
          end
          @layout.cover_break(doc)
        end

        def render_front(model, doc)
          render_statements(model.boilerplate, doc)
          doc.page_break
          @toc_builder.render(model, doc)
          @preface_renderer.render(model.preface, doc) if model.preface
          @layout.front_break(doc)
        end

        def render_statements(boilerplate, doc)
          @cover.statement_box(doc) do |cell|
            @boilerplate_renderer.render_statements(boilerplate, cell)
          end
        end

        def render_body(model, doc)
          visit_sections(model.sections, doc) if model.sections
          model.annex&.each { |annex| dispatch(annex, doc) }
          visit_bibliography(model.bibliography, doc) if model.bibliography
          @colophon_renderer.render(model.colophon, doc) if model.colophon
          @indexsect_renderer.render(model.indexsect, doc) if model.indexsect
        end

        # ISO's custom properties and XML parts describe ISO documents.
        def apply_custom_properties(_model, _doc); end

        def apply_custom_xml(_doc); end

        # Uniword types a metafile as a generic byte stream.
        def save_document(model, output_path)
          model.image_parts&.each_value do |part|
            next unless part.target.end_with?(".emf")

            part.content_type = "image/x-emf"
          end
          super
        end
      end
    end
  end
end
