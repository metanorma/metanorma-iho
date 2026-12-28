# frozen_string_literal: true

module Metanorma
  module Iho
    module Docx
      # Page geometry and running furniture (iho.scss and header.html),
      # in twips.
      class Layout
        SHORT_SIDE = 11_906
        LONG_SIDE = 16_838
        MARGIN = 1440
        HEADER = 709
        FRONT_FOOTER = 986
        BODY_FOOTER = 1094
        TEXT_WIDTH = SHORT_SIDE - (2 * MARGIN)

        def initialize(metadata, labels)
          @header = metadata[:docnumber].to_s
          owner = labels["org_name"] ||
            "International Hydrographic Organization"
          rights = labels["all_rights_reserved"] || "All rights reserved"
          @owner = "© #{owner}\u00a0#{metadata[:docyear]}\u00a0– #{rights}"
          @orientation = "portrait"
          @body_started = false
          @numbered = false
        end

        def text_width
          width, = page_dimensions
          width - (2 * MARGIN)
        end

        # The cover is one full-page table with no header or footer.
        def cover_break(doc)
          doc.section_break do |section|
            section.page_size(width: SHORT_SIDE, height: LONG_SIDE)
            section.margins(top: 1613, bottom: 720, left: 811, right: 811,
                            header: HEADER, footer: 720)
          end
        end

        def front_break(doc)
          doc.section_break do |section|
            page(section, FRONT_FOOTER)
            number_pages(section, "lowerRoman")
            furniture(section, bold_page: false)
          end
          @body_started = true
        end

        def body(doc)
          doc.section { |section| body_section(section) }
        end

        # A change of orientation closes the current body section.
        def page_break(doc, orientation)
          unless @body_started && orientation && orientation != @orientation
            return doc.page_break
          end

          doc.section_break { |section| body_section(section) }
          @orientation = orientation
        end

        private

        def body_section(section)
          page(section, BODY_FOOTER)
          number_pages(section, "decimal", start: (1 unless @numbered))
          @numbered = true
          furniture(section, bold_page: true)
        end

        # Not section.page_numbering(format:): that writes w:format,
        # which Word ignores.
        def number_pages(section, format, start: nil)
          section.model.page_numbering =
            Uniword::Wordprocessingml::PageNumbering.new(fmt: format,
                                                         start: start)
        end

        def page_dimensions
          sides = [SHORT_SIDE, LONG_SIDE]
          @orientation == "landscape" ? sides.reverse : sides
        end

        def page(section, footer)
          width, height = page_dimensions
          section.page_size(width: width, height: height,
                            orientation: @orientation)
          section.margins(top: MARGIN, bottom: MARGIN, left: MARGIN,
                          right: MARGIN, header: HEADER, footer: footer)
        end

        # Outer edges: even pages left, odd pages right.
        def furniture(section, bold_page:)
          { "default" => "right", "even" => "left" }.each do |type, side|
            section.header(type: type) do |header|
              header.paragraph(@header) do |para|
                para.style = "Header"
                para.align = side
              end
            end
            section.footer(type: type) do |footer|
              footer.paragraph { |para| footer_line(para, type, bold_page) }
            end
          end
        end

        def footer_line(para, type, bold_page)
          para.style = "Footer"
          parts = [[run(@owner)], page_field(bold_page)]
          parts.reverse! if type == "even"
          runs = parts.first + [right_tab] + parts.last
          runs.each { |item| para << item }
        end

        def run(text)
          Uniword::Wordprocessingml::Run.new(text: text)
        end

        def right_tab
          Uniword::Wordprocessingml::Run.new(
            position_tab: Uniword::Wordprocessingml::PositionTab.new(
              relative_to: "margin", alignment: "right", leader: "none",
            ),
          )
        end

        def page_field(bold)
          runs = [field_char("begin"), instruction(" PAGE "),
                  field_char("separate"), field_char("end")]
          return runs unless bold

          runs.each do |item|
            item.properties = Uniword::Wordprocessingml::RunProperties.new(
              bold: Uniword::Properties::Bold.new,
            )
          end
        end

        def field_char(kind)
          Uniword::Wordprocessingml::Run.new(
            field_char: Uniword::Wordprocessingml::FieldChar.new(
              fldCharType: kind,
            ),
          )
        end

        def instruction(text)
          Uniword::Wordprocessingml::Run.new(
            instr_text: Uniword::Wordprocessingml::InstrText.new(text: text),
          )
        end
      end
    end
  end
end
