# frozen_string_literal: true

module Metanorma
  module Iho
    module Html
      # Renders IHO documents on the harness's standard renderer: IHO
      # documents reuse the standoc section vocabulary, so only the
      # flavor-owned root and the clause/title pair left to flavors
      # need defining here.
      class Renderer < Metanorma::Html::StandardRenderer
        register_render "Metanorma::Iho::Document::Root",
                        :render_standard_document

        # --- Flavor theme wiring ---

        # The flavor's own theme dir, loaded through the same
        # Theme.from_theme_dir path the harness's theme_override seam
        # uses (BaseRenderer#load_theme_override): IHO rendering reads
        # this gem's theme.yaml + assets/ + templates/ directly and
        # never falls back to the engine's data/themes copies. A taste
        # layered over IHO resolves its own theme home when its publisher
        # matches the document (for example, iala). An explicit `theme:`
        # passed to Generator.generate still wins.
        def resolve_theme
          return load_theme_override(@theme_override) if @theme_override

          name = flavor_name
          if name && name != :iho
            begin
              return Metanorma::Html::Theme.load(name)
            rescue ArgumentError
              # Flavor without a theme home: keep the IHO base theme.
              nil
            end
          end
          Metanorma::Html::Theme.from_theme_dir(THEME_DIR)
        end

        def front_matter_assigns(doc)
          super.merge(
            "publisher_logos" => publisher_logo_spans(
              slot: "cover", height: 48, span_class: "cover-logo"
            ),
          )
        end

        # IHO cover matter: document identity strapline, development
        # stage and publisher line, content-equivalent to the former
        # isodoc title page (html_iho_titlepage.html).
        def render_coverpage(doc)
          super + render_liquid("_element.html.liquid", {
            "tag" => "div",
            "extra_attrs" => element_attrs(class: "iho-cover-details"),
            "content" => iho_cover_details(doc),
          })
        end

        def iho_cover_details(doc)
          bibdata = doc.bibdata
          return "" unless bibdata

          lines = []
          docnumber = scalar_bibdata_value(bibdata, :docnumber)
          edition = iho_edition(bibdata)
          identity = [
            docnumber ? "S-#{docnumber}" : nil,
            edition ? "#{iho_label('edition', 'Edition')} #{edition}" : nil,
          ].compact.join(" · ")
          lines << identity unless identity.empty?

          stage = iho_stage(bibdata)
          lines << stage if stage

          lines << "#{publisher_abbr(bibdata)} Standard" if docnumber

          owner_line = iho_copyright_line(bibdata)
          lines << owner_line if owner_line

          lines.map { |l| render_liquid("_element.html.liquid", {
            "tag" => "p",
            "extra_attrs" => "",
            "content" => escape_html(l),
          }) }.join
        end

        # Locale label from the flavor's view label vocabulary, with the
        # document language's flavor table as the fallback and an English
        # default for documents whose labels predate the vocabulary.
        def iho_label(key, default)
          labels = i18n_labels["view_labels"]
          value = labels.is_a?(Hash) ? labels[key] : nil
          if value.to_s.empty?
            value = Metanorma::Iho::LocaleLabels.view_labels(language)[key]
          end
          value.is_a?(String) && !value.empty? ? value : default
        end

        def scalar_bibdata_value(bibdata, attr_name)
          v = bibdata.respond_to?(attr_name) ? bibdata.public_send(attr_name) : nil
          v.is_a?(String) ? v : nil
        end

        def iho_edition(bibdata)
          return nil unless bibdata.respond_to?(:edition)

          Array(bibdata.edition).filter_map do |e|
            next e if e.is_a?(String)
            next e.content if e.respond_to?(:content) && e.content.is_a?(String)

            nil
          end.first
        end

        def iho_stage(bibdata)
          st = bibdata.respond_to?(:status) ? bibdata.status : nil
          stage = st.respond_to?(:stage) ? st.stage : nil
          # status.stage is an Array of StageElement (mixed-content):
          # stringifying the array inspects model objects and can hit
          # self-referential structures — extract the text value.
          element = Array(stage).first
          return nil unless element.respond_to?(:value)

          text = Array(element.value).join.strip
          return nil if text.empty?

          label = text.split("-").map(&:capitalize).join(" ")
          abbr = element.respond_to?(:abbreviation) ? element.abbreviation : nil
          abbr = Array(abbr).filter_map { |a| a.respond_to?(:value) ? Array(a.value).join.strip : nil }.first
          abbr && !abbr.empty? ? "#{label} (#{abbr})" : label
        end

        # The cover identity strapline follows the document's publisher:
        # the first publisher organization's abbreviation, "IHO" when the
        # document does not name one.
        def publisher_abbr(bibdata)
          orgs = bibdata.respond_to?(:contributor) ? Array(bibdata.contributor) : []
          abbr = orgs.filter_map do |c|
            role = c.respond_to?(:role) ? Array(c.role).first : nil
            next unless role.respond_to?(:type) && role.type.to_s == "publisher"

            org = c.respond_to?(:organization) ? Array(c.organization).first : nil
            next unless org.respond_to?(:abbreviation)

            a = org.abbreviation
            a.is_a?(String) ? a : nil
          end.first
          abbr.nil? || abbr.empty? ? "IHO" : abbr
        end

        def iho_copyright_line(bibdata)
          cr = bibdata.respond_to?(:copyright) ? bibdata.copyright : nil
          entry = Array(cr).first
          return nil unless entry

          year = entry.respond_to?(:from) ? entry.from : nil
          year = nil unless year.is_a?(String)
          owner_name = nil
          owner = entry.respond_to?(:owner) ? Array(entry.owner).first : nil
          if owner.respond_to?(:content) && owner.content.is_a?(String)
            owner_name = owner.content
          elsif owner.respond_to?(:name)
            names = owner.name
            owner_name = names.is_a?(Array) ? names.filter_map do |n|
              n.respond_to?(:content) && n.content.is_a?(String) ? n.content : nil
            end.first : (names.is_a?(String) ? names : nil)
          end
          return nil unless owner_name

          year ? "© #{year} #{owner_name}" : owner_name
        end
        register_render "Metanorma::Standoc::Document::Sections::Sections",
                        :render_sections

        # IHO bibdata carries a structured IsoLocalizedTitle, which the
        # harness's generic title extraction does not decompose.
        def extract_display_title(bibdata)
          title = super
          return title unless title.nil? || title.to_s.empty?

          localized = bibdata.respond_to?(:title) ? bibdata.title : nil
          return title unless localized.is_a?(Metanorma::Iso::Document::Metadata::IsoLocalizedTitle)

          text = localized.to_s
          text && !text.empty? ? text : title
        end

        def render_sections(sections, **_opts)
          children = collect_ordered_children(sections)
          parts = []
          children.each do |node|
            next if node.is_a?(String)
            next if is_title_element?(node, sections)

            parts << (render(node, level: 1) || "")
          end
          parts.join
        end

        # The harness registers ContentSection / DefinitionSection to
        # :render_clause but leaves the method to flavors; ISO defines
        # the same pair in its renderer.
        def render_clause(clause, level: 1, **_opts)
          attrs = element_attrs(id: safe_attr(clause, :id))
          title = render_title(clause, level)
          content = render_ordered_content(clause, level)
          render_liquid("_element.html.liquid", "tag" => "div",
                                                "extra_attrs" => attrs,
                                                "content" => "#{title}#{content}")
        end

        def render_title(section, level)
          title_element = safe_attr(section, :fmt_title) ||
                          safe_attr(section, :title)
          return nil unless title_element

          section_id = safe_attr(section, :id)
          title_content = render_mixed_inline(title_element)
          register_toc_entry(id: section_id, level: level,
                             text: extract_plain_text(title_element))

          h = "h#{[[level, 6].min, 1].max}"
          render_liquid("_heading.html.liquid", tag: h, class_attr: "",
                                                content: title_content)
        end
      end
    end
  end
end
