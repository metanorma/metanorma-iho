# frozen_string_literal: true

require "base64"
require "moxml"
require "tempfile"

module IsoDoc
  module Iho
    module Docx
      # word_iho_titlepage.html: the cover's text boxes and logos, laid out
      # as a fixed table, and the boxed statements that follow it.
      class Cover
        # Columns: logo mark, logo description, two spacers, feedback box.
        COLUMNS = [1474, 1460, 934, 1926, 4490].freeze
        LOGO_WIDTH = 920_000 # EMU
        LOGO_HEIGHT = 850_900
        BOX_WIDTH = 8708
        BOX_INDENT = 534

        def initialize(metadata, labels)
          @meta = metadata
          @labels = labels
          @files = []
        end

        # Yields the feedback box, which the caller fills.
        def render(doc, &)
          @doc = doc
          table = fixed_table(COLUMNS, margin: 0)
          number_row(table)
          title_rows(table)
          logo_rows(table, &)
          add(table, COLUMNS)
        end

        # Yields the single bordered cell of the statements page.
        def statement_box(doc)
          @doc = doc
          table = fixed_table([BOX_WIDTH], margin: 108)
          table.indent(BOX_INDENT)
          table.row do |row|
            row.cell do |cell|
              size(cell, BOX_WIDTH)
              outline(cell, "000000", 8)
              yield cell
              blank(cell) if cell.model.paragraphs.empty?
            end
          end
          add(table, [BOX_WIDTH])
        end

        private

        # The grid is set last: each added row resizes it.
        def add(table, widths)
          table.model.grid.columns = widths.map do |width|
            Uniword::Wordprocessingml::GridCol.new(width: width)
          end
          @doc << table
        end

        def fixed_table(widths, margin:)
          table = Uniword::Builder::TableBuilder.new
          properties = table.model.properties
          properties.table_layout =
            Uniword::Properties::TableLayout.new(type: "fixed")
          properties.table_cell_margin = cell_margins(margin)
          table.width(widths.sum, rule: "dxa")
          table
        end

        def cell_margins(width)
          side = Uniword::Properties::Margin.new(w: width, type: "dxa")
          Uniword::Properties::TableCellMargin.new(left: side, right: side)
        end

        def row(table, height)
          table.row do |row|
            row.model.properties =
              Uniword::Wordprocessingml::TableRowProperties.new(
                tr_height: Uniword::Wordprocessingml::TrHeight.new(
                  value: height, height_rule: "exact",
                ),
              )
            yield row
          end
        end

        # A cell over +span+ columns starting at +column+.
        def cell(row, column, span: 1, merge: nil, align: nil)
          row.cell do |cell|
            size(cell, COLUMNS[column, span].sum)
            cell.column_span(span) if span > 1
            cell.row_span(1) if merge == :start
            cell.row_span_continue if merge == :continue
            cell.vertical_align(align) if align
            yield cell if block_given?
            blank(cell) if cell.model.paragraphs.empty?
          end
        end

        def size(cell, width)
          cell.width(width, rule: "dxa")
        end

        def blank(cell)
          cell << paragraph("CoverGap")
        end

        def number_row(table)
          edition = @meta[:edition]
          label = @labels["edition"].to_s.capitalize
          label = "Edition" if label.empty?
          text = [@meta[:docnumber], (label if edition), edition]
            .compact.join(" ")
          row(table, 1097) do |row|
            cell(row, 0, span: 2, align: "center") do |box|
              box.shading(fill: "F1EACA")
              box << paragraph("CoverNumber", text)
            end
            cell(row, 2, span: 3)
          end
        end

        def title_rows(table)
          row(table, 7413) do |row|
            cell(row, 0)
            cell(row, 1, span: 4, merge: :start, align: "center") do |box|
              outline(box, "001532", 4, %i[top left right])
              box << paragraph("CoverTitle", plain(@meta[:doctitle]))
            end
          end
          row(table, 1344) do |row|
            cell(row, 0) { |box| logo(box, :logo_mark) }
            cell(row, 1, span: 4, merge: :continue) do |box|
              outline(box, "001532", 4, %i[bottom left right])
            end
          end
        end

        def logo_rows(table, &)
          sign_row(table, &)
          continued_row(table, 490) { |row| cell(row, 0, span: 4) }
          continued_row(table, 1343) { |row| copublisher_cells(row) }
          continued_row(table, 580) { |row| cell(row, 0, span: 4) }
        end

        def sign_row(table)
          row(table, 1344) do |row|
            cell(row, 0) { |box| logo(box, :logo_sign) }
            cell(row, 1) { |box| logo(box, :logo_desc) }
            cell(row, 2, span: 2)
            cell(row, 4, merge: :start, align: "bottom") do |box|
              box.shading(fill: "00AC9E")
              yield box
              whiten(box)
            end
          end
        end

        def continued_row(table, height)
          row(table, height) do |row|
            yield row
            cell(row, 4, merge: :continue) do |box|
              box.shading(fill: "00AC9E")
            end
          end
        end

        def copublisher_cells(row)
          logos = Array(@meta[:copublisher_logos]).first(3)
          [[0, 1], [1, 1], [2, 2]].each_with_index do |(column, span), i|
            cell(row, column, span: span) do |box|
              file = logos[i] && data_file(logos[i])
              picture(box, file) if file
            end
          end
        end

        # The old document embedded the metafile form of each logo.
        def logo(cell, key)
          file = @meta[:"#{key}_emf"]
          picture(cell, file) if file
        end

        def picture(cell, file)
          para = Uniword::Builder::ParagraphBuilder.new
          para.style = "CoverGap"
          para << Uniword::Builder::ImageBuilder.create_run(
            @doc, file, width: LOGO_WIDTH, height: LOGO_HEIGHT,
                        alt_text: "Publisher logo"
          )
          cell << para
        end

        def data_file(uri)
          type, data = uri.to_s.match(%r{\Adata:image/([a-z]+)[^,]*,(.*)}m)
            &.captures
          return unless data

          file = Tempfile.new(["copublisher", ".#{type}"])
          file.binmode
          file.write(Base64.decode64(data))
          file.close
          @files << file
          file.path
        end

        def paragraph(style, text = nil)
          para = Uniword::Builder::ParagraphBuilder.new
          para.style = style
          para << text if text
          para
        end

        def plain(markup)
          text = markup.to_s.gsub(%r{<br\b[^>]*>}, "\n")
          context = Moxml.new { |c| c.strict_parsing = false }
          Moxml::DocumentFragment.parse(text, context).text.strip
        end

        def outline(cell, color, eighths, sides = %i[top bottom left right])
          line = Uniword::Wordprocessingml::Border.new(
            val: "single", sz: eighths, space: 0, color: color,
          )
          cell.model.properties.borders =
            Uniword::Wordprocessingml::TableCellBorders.new(
              **sides.to_h { |side| [side, line] },
            )
        end

        # The feedback statement is white on the teal box, links included.
        def whiten(cell)
          white = Uniword::Properties::ColorValue.new(value: "FFFFFF")
          cell.model.paragraphs.each do |para|
            runs = para.runs + para.hyperlinks.flat_map(&:runs)
            runs.each do |run|
              run.properties ||= Uniword::Wordprocessingml::RunProperties.new
              run.properties.color = white
            end
          end
        end
      end
    end
  end
end
