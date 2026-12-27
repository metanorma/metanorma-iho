# frozen_string_literal: true

require "metanorma/standoc"
require "metanorma/iso/document/models"
require_relative "label_style"
module Metanorma
  module Iho
    autoload :Html, File.expand_path("html", __dir__)
  end
end

module Metanorma
  module Iho::Document
    autoload :Metadata, "metanorma/iho/document/metadata"
    autoload :Root, "metanorma/iho/document/root"
  end
end

module Metanorma
  existing = defined?(Metanorma::IhoDocument) && Metanorma::IhoDocument
  if !existing.equal?(Metanorma::Iho::Document)
    Metanorma.send(:remove_const, :IhoDocument) if existing
    IhoDocument = Metanorma::Iho::Document
  end
end

# OCP adoption: ONE registration in the metanorma-core flavor table
require "metanorma-core"

Metanorma::Core::Flavors.register(Metanorma::Core::Flavor.new(
  name: :iho,
  gem: "metanorma-iho",
  model_root: Metanorma::Iho::Document::Root,
  pubid_module: :"Pubid::Iho",
  # The label style is the document's, not an output engine's: an S-4
  # Part document numbers through the S-4 label style, every other IHO
  # document through the IHO one; every output asks the same resolver.
  label_style: Metanorma::Iho::LabelStyle::RESOLVER,
  renderers: { html: lambda do |_document, **_options|
    # The IHO subclass carries the flavor registrations (Root/Sections
    # dispatch) and the IHO cover renderer; the base StandardRenderer
    # would render IHO documents unflavored.
    require "metanorma/iho/html/renderer"
    Metanorma::Iho::Html::Renderer
  end },
))
