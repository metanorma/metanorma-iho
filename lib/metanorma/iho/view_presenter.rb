# frozen_string_literal: true

module Metanorma
  module Iho
    # Derives view presentation values for IHO collection view entries
    # (leaf Section, Part, complete Edition and Records of Updates views)
    # from the collection model node, its context and the flavor's static
    # profile. Titles, numbering, anchors, links and locale labels are
    # computed from node identity/metadata and ancestors; they are never
    # read from document wrappers or hand-maintained order/anchor lists.
    class ViewPresenter
      def initialize(profile: nil, labels: LocaleLabels)
        @profile = profile || SiteProfile.load
        @labels = labels
      end

      attr_reader :profile

      # Present a collection view entry
      # (Metanorma::Document::Collection::Entry).
      def present(entry, graph: nil, locale: nil)
        node = entry.node
        loc = resolve_locale(node, locale)
        build(
          node,
          locale: loc,
          contexts: contexts_from_entry(entry.ancestors),
          link_inputs: entry_link_inputs(entry.outgoing_links),
          graph: graph,
        )
      end

      # Present a node directly, using graph context when supplied.
      def present_node(node, graph: nil, locale: nil)
        loc = resolve_locale(node, locale)
        contexts = graph ? contexts_from_nodes(graph.ancestors_of(node)) : []
        build(
          node,
          locale: loc,
          contexts: contexts,
          link_inputs: node_link_inputs(node, graph),
          graph: graph,
        )
      end

      def node_link_inputs(node, graph)
        graph ? graph_link_inputs(graph.outgoing_relations(node)) : []
      end

      def title_for(node, locale: nil)
        loc = resolve_locale(node, locale)
        values = template_values(node, loc)
        rule = title_rule_for(node)
        base = node.title.to_s.strip
        return base unless rule

        render_title(rule, values, base)
      end

      # Authored S-4 numbering: the node's own metadata value (number,
      # anchor, partnumber, sequence), never a positional structural count.
      def numbering_for(node)
        policy = profile.numbering
        return nil if policy.nil?

        policy.metadata_keys.each do |key|
          value = metadata_value(node, key)
          next if blank?(value)

          return value.to_s.strip
        end
        nil
      end

      # Source anchor shared across locale variants: the node's anchor
      # metadata, then an identity alias, then the canonical identity.
      # Locale-qualified node ids are only the last resort.
      def anchor_for(node)
        key = profile.anchors&.metadata_key || "anchor"
        candidates = [metadata_value(node, key), *Array(node.aliases),
                      node.canonical_id, node.id]
        candidates.find { |value| !blank?(value) }.to_s
      end

      def address_for(node, contexts: [])
        root = contexts.first
        base = address_base(node, root)
        return base if root.nil? || root["id"].to_s == node.id.to_s

        anchor = anchor_for(node)
        anchor.empty? ? base : "#{base}##{anchor}"
      end

      def label_for(node, locale: nil)
        loc = LocaleLabels.normalize_locale(locale || resolve_locale(node, nil))
        key = profile.label_key(presentation_kind(node))
        @labels.view_labels(loc, key: label_group).fetch(key, nil) || key
      end

      def labels_for(locale)
        @labels.view_labels(LocaleLabels.normalize_locale(locale),
                            key: label_group)
      end

      # The locale-table group named by the profile's labels hook.
      def label_group
        key = profile.labels&.key.to_s
        key.empty? ? "view_labels" : key
      end

      def metadata_for(node)
        scope = node.variant_scope
        {
          "canonical" => node.canonical_id.to_s,
          "aliases" => Array(node.aliases).map(&:to_s),
          "content_hash" => node.content_hash.to_s,
          "variant" => scope.to_scope_hash.transform_keys(&:to_s),
          "metadata" => (node.metadata || {}).transform_keys(&:to_s),
        }
      end

      private

      def build(node, locale:, contexts:, link_inputs:, graph:)
        ViewPresentation::Entry.new(
          identity_attributes(node, locale)
            .merge(context_attributes(node, locale, contexts))
            .merge(link_attributes(locale, graph, link_inputs)),
        )
      end

      def address_base(node, root)
        base = root ? root["address"].to_s.split("#", 2).first : ""
        base.empty? ? node.canonical_id.to_s : base
      end

      def identity_attributes(node, locale)
        {
          id: node.id.to_s,
          kind: node.kind.to_s,
          presentation_kind: presentation_kind(node),
          locale: locale,
          edition: edition_for(node),
        }.merge(title_attributes(node, locale),
                provenance_attributes(node))
      end

      def title_attributes(node, locale)
        {
          title: title_for(node, locale: locale),
          label: label_for(node, locale: locale),
          numbering: numbering_for(node),
          anchor: anchor_for(node),
        }
      end

      def provenance_attributes(node)
        {
          canonical_identity: node.canonical_id.to_s,
          aliases: Array(node.aliases).map(&:to_s),
          metadata: metadata_for(node),
        }
      end

      def context_attributes(node, locale, contexts)
        {
          address: address_for(node, contexts: contexts),
          labels: labels_for(locale),
        }
      end

      def link_attributes(locale, graph, link_inputs)
        {
          links: links_for(link_inputs, graph: graph, locale: locale),
        }
      end

      def presentation_kind(node)
        kind = node.kind.to_s
        role = metadata_value(node, "role").to_s
        return "appendix" if kind == "annex" && role == "appendix"
        return "records_of_updates" if kind == "section" &&
          role == "record-of-updates"

        kind
      end

      def title_rule_for(node)
        profile.title_rule(presentation_kind(node)) ||
          profile.title_rule(node.kind.to_s)
      end

      def template_values(node, locale)
        {
          "label" => label_for(node, locale: locale),
          "title" => node.title.to_s,
          "number" => numbering_for(node).to_s,
          "anchor" => anchor_for(node).to_s,
          "edition" => edition_for(node).to_s,
          "id" => node.id.to_s,
          "canonical" => node.canonical_id.to_s,
        }.merge(template_metadata_values(node))
      end

      def template_metadata_values(node)
        {
          "partnumber" => metadata_value(node, "partnumber").to_s,
          "target" => target_label(node),
          "edition_or_amendment" =>
            metadata_value(node, "edition_or_amendment").to_s,
          "promulgated_by" => metadata_value(node, "promulgated_by").to_s,
          "sequence" => metadata_value(node, "sequence").to_s,
        }
      end

      def target_label(node)
        labels = metadata_value(node, "target_labels")
        first = Array(labels).map(&:to_s).find { |value| !value.empty? }
        first || metadata_value(node, "target").to_s
      end

      def render_title(rule, values, base)
        template = rule.template.to_s
        return base if unusable_template?(template, values)

        rendered = expand_template(template, values).strip
        return base if rendered.empty? ||
          prefix_duplicate?(rule, template, base, values)

        rendered
      end

      def unusable_template?(template, values)
        template.empty? || missing_values?(template, values)
      end

      def prefix_duplicate?(rule, template, base, values)
        rule.dedupe_prefix && !base.empty? &&
          duplicate_prefix?(template, base, values)
      end

      def missing_values?(template, values)
        template.scan(/\{([a-z_]+)\}/).flatten.uniq
          .reject { |name| name == "title" }
          .any? { |name| values[name].to_s.empty? }
      end

      def duplicate_prefix?(template, base, values)
        prefix = rendered_prefix(template, values)
        return true if prefix_starts?(base, prefix)

        number_prefix?(base, values["number"].to_s)
      end

      def rendered_prefix(template, values)
        expand_template(template.split("{title}", 2).first.to_s, values).strip
      end

      def prefix_starts?(base, prefix)
        !prefix.empty? && base.downcase.start_with?(prefix.downcase)
      end

      def number_prefix?(base, number)
        return false if number.empty?

        base.match?(/\A\S+\s+#{Regexp.escape(number)}(?:\b|\s)/i)
      end

      def expand_template(template, values)
        template.gsub(/\{([a-z_]+)\}/) do
          values.fetch(Regexp.last_match(1), "").to_s
        end
      end

      def edition_for(node)
        value = metadata_value(node, "edition")
        return value.to_s unless blank?(value)

        node.variant_scope.edition.to_s
      end

      def resolve_locale(node, override)
        value = override.to_s.strip
        value = raw_node_locale(node).to_s if value.empty?
        value = profile.language.to_s if value.empty?
        LocaleLabels.normalize_locale(value)
      end

      def raw_node_locale(node)
        scope = node.variant_scope
        value = scope.locale.to_s
        value = scope.language.to_s if value.empty?
        value.empty? ? nil : value
      end

      def node_locale(node)
        raw = raw_node_locale(node)
        raw ? LocaleLabels.normalize_locale(raw) : nil
      end

      def contexts_from_entry(ancestors)
        Array(ancestors).map do |ancestor|
          context_hash(ancestor.id, ancestor.kind, ancestor.title,
                       ancestor.address, ancestor.anchor)
        end
      end

      def contexts_from_nodes(nodes)
        Array(nodes).map do |ancestor|
          context_hash(ancestor.id, ancestor.kind, ancestor.title,
                       ancestor.canonical_id, anchor_for(ancestor))
        end
      end

      def context_hash(id, kind, title, address, anchor)
        {
          "id" => id.to_s,
          "kind" => kind.to_s,
          "title" => title.to_s,
          "address" => address.to_s,
          "anchor" => anchor.to_s,
        }
      end

      def entry_link_inputs(links)
        Array(links).map do |link|
          {
            "type" => link.type.to_s,
            "target" => link.target.to_s,
            "title" => link.target_title.to_s,
            "order" => link.order,
            "role" => link.role.to_s,
            "metadata" => normalize_metadata(link.metadata),
          }
        end
      end

      def graph_link_inputs(relations)
        Array(relations).map do |relation|
          {
            "type" => relation.type.to_s,
            "target" => relation.to.to_s,
            "title" => "",
            "order" => relation.order,
            "role" => relation.role.to_s,
            "metadata" => normalize_metadata(relation.metadata),
          }
        end
      end

      def normalize_metadata(metadata)
        (metadata || {}).transform_keys(&:to_s)
      end

      def links_for(inputs, graph:, locale:)
        inputs.map do |input|
          target = resolve_link_target(graph, input["target"], locale)
          link_record(input, target, locale)
        end
      end

      def resolve_link_target(graph, reference, locale)
        return nil if graph.nil? || blank?(reference)

        candidates = graph.resolve_all(reference)
        return nil if candidates.empty?

        localized_candidate(candidates, locale) || candidates.first
      end

      def localized_candidate(candidates, locale)
        return nil unless locale_variant_links?

        candidates.find { |candidate| node_locale(candidate) == locale }
      end

      def locale_variant_links?
        profile.links.nil? || profile.links.locale_variant
      end

      def link_record(input, target, locale)
        return unresolved_link_record(input) if target.nil?

        resolved_link_record(input, target, locale)
      end

      def unresolved_link_record(input)
        reference = input["target"].to_s
        ViewPresentation::Link.new(
          type: input["type"],
          target: reference,
          canonical_identity: reference,
          title: blank_string_or_nil(input["title"]),
          role: blank_string_or_nil(input["role"]),
          order: input["order"],
          metadata: input["metadata"],
        )
      end

      def resolved_link_record(input, target, locale)
        ViewPresentation::Link.new(
          resolved_link_attributes(input, target, locale),
        )
      end

      def resolved_link_attributes(input, target, locale)
        {
          type: input["type"],
          target: target.id.to_s,
          canonical_identity: target.canonical_id.to_s,
          title: link_title(input, target, locale),
        }.merge(resolved_target_attributes(input, target))
      end

      def resolved_target_attributes(input, target)
        {
          anchor: anchor_for(target),
          locale: node_locale(target),
          role: blank_string_or_nil(input["role"]),
          order: input["order"],
          metadata: input["metadata"],
        }
      end

      def link_title(input, target, locale)
        title = title_for(target, locale: locale)
        title.empty? ? input["title"].to_s : title
      end

      def blank_string_or_nil(value)
        text = value.to_s
        text.empty? ? nil : text
      end

      def metadata_value(node, key)
        node.metadata_value(key)
      end

      def blank?(value)
        value.nil? || value.to_s.strip.empty?
      end
    end
  end
end
