# frozen_string_literal: true

module Metanorma
  module Iho
    module Docx
      # The paragraph and character styles of wordstyle.scss and iho.scss.
      # Font sizes are half-points, paragraph geometry is in twips.
      class Styles
        BLUE = "0E1A85"

        PARAGRAPHS = {
          "Normal" => { after: 240 },
          "Header" => { line: 240 },
          "Footer" => { size: 20 },
          "Foreword Title" => { color: BLUE, before: 310, after: 240,
                                level: 0 },
          "Intro Title" => { color: BLUE, before: 310, after: 240,
                             level: 0 },
          "ANNEX" => { color: BLUE, bold: true, align: "center", after: 480,
                       level: 0 },
          "Biblio Title" => { color: BLUE, align: "center", after: 310,
                              level: 0 },
          "zz Contents" => { color: BLUE, before: 960, after: 310 },
          "Term Num" => { bold: true, after: 0 },
          "Terms" => { after: 0 },
          "Figure Title" => { size: 22, bold: true, align: "center",
                              after: 120 },
          "Figure Graphic" => { align: "center" },
          "Table Title" => { size: 22, align: "center", after: 120 },
          "Table Header" => { size: 22, bold: true, after: 0 },
          "Table Body" => { size: 22, after: 0 },
          "Table Footnote" => { size: 20, align: "both", after: 60 },
          "Footnote Text" => { size: 20, after: 0 },
          "Note" => { size: 22, align: "both" },
          "Example" => { size: 22, left: 720, right: 720 },
          "Quote" => { align: "both", left: 720, right: 720 },
          "Admonition Title" => { size: 22, bold: true, align: "center",
                                  after: 120 },
          "Admonition" => { italic: true, color: "4472C4", left: 1152,
                            right: 1152 },
          "Sourcecode" => { size: 20, font: :monospacefont, before: 120,
                            after: 120 },
          "Formula" => { align: "center" },
          "Definition" => { align: "both" },
          "Biblio" => { left: 663, hanging: 663 },
          "zz Copyright" => { align: "both" },
          "zz Copyright Hdr" => { bold: true },
          "Cover Number" => { bold: true, left: 283, after: 0 },
          "Cover Title" => { size: 56, bold: true, color: "00004C",
                             align: "center", left: 567, right: 567,
                             after: 0 },
          "Cover Feedback" => { size: 16, color: "FFFFFF", align: "right",
                                left: 283, right: 283, after: 0 },
          "Cover Gap" => { size: 2, after: 0 },
        }.freeze

        # [size, space before]: not bold, as in the Word document.
        HEADINGS = [[26, 270], [24, 60], [22, 60], [22, 60], [22, 60],
                    [22, 60]].freeze

        CHARACTERS = {
          "Hyperlink" => { color: "0000FF", underline: true },
          "Footnote Reference" => { superscript: true },
          "Inline Code" => { font: :monospacefont },
          "Inline Code Bold" => { font: :monospacefont, bold: true },
          "Inline Code Italic" => { font: :monospacefont, italic: true },
        }.freeze

        def initialize(options)
          @options = options
        end

        def apply(styles)
          @styles = styles
          PARAGRAPHS.each { |name, config| paragraph_style(name, config) }
          headings
          lists
          contents
          CHARACTERS.each { |name, config| character_style(name, config) }
        end

        private

        def headings
          HEADINGS.each_with_index do |(size, before), level|
            paragraph_style("Heading#{level + 1}",
                            size: size, before: before, after: 240,
                            left: 567, hanging: 567, level: level)
          end
        end

        def lists
          (1..4).each do |level|
            %w[ListContinue ListNumber].each do |prefix|
              paragraph_style("#{prefix}#{level}",
                              left: 360 * level, hanging: 360, after: 120)
            end
          end
        end

        def contents
          (1..6).each do |level|
            paragraph_style("TOC#{level}",
                            before: (level == 1 ? 120 : 0), after: 0,
                            left: 720, hanging: 720, right: 500,
                            leader_tab: Layout::TEXT_WIDTH)
          end
        end

        def paragraph_style(name, config)
          model = style(name, "paragraph", config)
          if name == "Normal"
            model.basedOn = nil
            model.default = true
          end
          model.pPr = paragraph(config)
          @styles.add_style(model, allow_overwrite: true)
        end

        def character_style(name, config)
          model = style(name, "character", config)
          model.basedOn = nil
          @styles.add_style(model, allow_overwrite: true)
        end

        def style(name, type, config)
          builder = Uniword::Builder::StyleBuilder.new(name)
          builder.type = type
          builder.bold if config[:bold]
          builder.italic if config[:italic]
          builder.color(config[:color]) if config[:color]
          model = builder.build
          run_properties(model, type, config)
          model
        end

        def run_properties(model, type, config)
          run = model.rPr ||= Uniword::Wordprocessingml::RunProperties.new
          # A character style keeps the size and face of its paragraph.
          if type == "paragraph" || config[:font]
            run.fonts = fonts(config.fetch(:font, :bodyfont))
          end
          size = config.fetch(:size) { 24 if type == "paragraph" }
          run.size = Uniword::Properties::FontSize.new(value: size) if size
          decorate(run, config)
        end

        def decorate(run, config)
          if config[:underline]
            run.underline =
              Uniword::Properties::Underline.new(value: "single")
          end
          return unless config[:superscript]

          run.vertical_align =
            Uniword::Properties::VerticalAlign.new(value: "superscript")
        end

        def fonts(key)
          default = key == :monospacefont ? "Fira Code" : "Arial"
          font = (@options[key] || default).split(",").first.delete('"')
          Uniword::Properties::RunFonts.new(ascii: font, h_ansi: font,
                                            east_asia: font, cs: font)
        end

        def paragraph(config)
          para = Uniword::Builder::ParagraphBuilder.new
          para.spacing(before: config.fetch(:before, 0),
                       after: config.fetch(:after, 240),
                       line: config[:line])
          para.align = config[:align] if config[:align]
          indent = config.slice(:left, :right, :hanging)
          para.indent(**indent) unless indent.empty?
          outline(para, config[:level]) if config[:level]
          tab(para, config[:leader_tab]) if config[:leader_tab]
          para.build.properties
        end

        def outline(para, level)
          para.outline_level =
            Uniword::Properties::OutlineLevel.new(value: level)
          para.keep_next
        end

        def tab(para, position)
          para << Uniword::Properties::TabStop.new(
            alignment: "right", position: position, leader: "dot",
          )
        end
      end
    end
  end
end
