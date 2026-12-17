# frozen_string_literal: true

require "lutaml/model"

module Metanorma
  module Iho
    # Presentation records derived for collection view entries. Each record
    # is a typed Lutaml model built by ViewPresenter from the collection
    # graph node, its context and the flavor profile; nothing here is read
    # from document wrappers or hand-maintained order/anchor lists.
    class ViewPresentation
      # One resolved outgoing link of a presented view entry.
      class Link < Lutaml::Model::Serializable
        attribute :type, :string
        attribute :target, :string
        attribute :canonical_identity, :string
        attribute :title, :string
        attribute :anchor, :string
        attribute :locale, :string
        attribute :role, :string
        attribute :order, :integer
        attribute :metadata, :hash, default: -> { {} }

        key_value do
          map "type", to: :type
          map "target", to: :target
          map "canonical_identity", to: :canonical_identity,
                                    render_nil: false
          map "title", to: :title, render_nil: false
          map "anchor", to: :anchor, render_nil: false
          map "locale", to: :locale, render_nil: false
          map "role", to: :role, render_nil: false
          map "order", to: :order, render_nil: false
          map "metadata", to: :metadata, render_empty: true
        end
      end

      # A presented view entry: the resolved title, label, numbering,
      # anchor, address, links, locale vocabulary and metadata derived for
      # one collection node in its context.
      class Entry < Lutaml::Model::Serializable
        attribute :id, :string
        attribute :kind, :string
        attribute :presentation_kind, :string
        attribute :locale, :string
        attribute :edition, :string
        attribute :title, :string
        attribute :label, :string
        attribute :numbering, :string
        attribute :anchor, :string
        attribute :address, :string
        attribute :canonical_identity, :string
        attribute :aliases, :string, collection: true, default: -> { [] }
        attribute :links, Link, collection: true, default: -> { [] }
        attribute :labels, :hash, default: -> { {} }
        attribute :metadata, :hash, default: -> { {} }

        key_value do
          map "id", to: :id
          map "kind", to: :kind
          map "presentation_kind", to: :presentation_kind,
                                   render_nil: false
          map "locale", to: :locale, render_nil: false
          map "edition", to: :edition, render_nil: false
          map "title", to: :title, render_nil: false
          map "label", to: :label, render_nil: false
          map "numbering", to: :numbering, render_nil: false
          map "anchor", to: :anchor, render_nil: false
          map "address", to: :address, render_nil: false
          map "canonical_identity", to: :canonical_identity,
                                    render_nil: false
          map "aliases", to: :aliases, render_empty: true
          map "links", to: :links, render_empty: true
          map "labels", to: :labels, render_empty: true
          map "metadata", to: :metadata, render_empty: true
        end
      end
    end
  end
end
