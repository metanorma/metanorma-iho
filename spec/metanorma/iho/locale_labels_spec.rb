# frozen_string_literal: true

require "spec_helper"

RSpec.describe Metanorma::Iho::LocaleLabels do
  it "lists the flavor's trilingual label tables" do
    expect(described_class.available_locales).to include("en", "fr", "es")
  end

  it "returns the English view label vocabulary" do
    labels = described_class.view_labels("en")
    expect(labels["part"]).to eq("Part")
    expect(labels["section"]).to eq("Section")
    expect(labels["edition"]).to eq("Edition")
    expect(labels["appendix"]).to eq("Appendix")
    expect(labels["record_of_updates"]).to eq("Record of updates")
    expect(labels["records_of_updates"]).to eq("Records of updates")
  end

  it "returns localized view labels for French and Spanish" do
    fr = described_class.view_labels("fr")
    expect(fr["part"]).to eq("Partie")
    expect(fr["section"]).to eq("Section")
    expect(fr["edition"]).to eq("Édition")
    expect(fr["record_of_updates"]).to eq("Relevé des mises à jour")

    es = described_class.view_labels("es")
    expect(es["part"]).to eq("Parte")
    expect(es["section"]).to eq("Sección")
    expect(es["edition"]).to eq("Edición")
    expect(es["record_of_updates"]).to eq("Registro de actualizaciones")
  end

  it "falls back to English for an unknown locale" do
    expect(described_class.view_labels("de"))
      .to eq(described_class.view_labels("en"))
    expect(described_class.label("de", "part")).to eq("Part")
  end

  it "normalizes regional locales to their base table" do
    expect(described_class.view_labels("fr-CA")["part"]).to eq("Partie")
    expect(described_class.label("es_MX", "edition")).to eq("Edición")
  end

  it "merges missing keys from English without losing locale entries" do
    labels = described_class.labels("fr")
    expect(labels["table_of_contents"]).to eq("Table des matières")
    expect(labels["view_labels"]["part"]).to eq("Partie")
    expect(labels["view_labels"]["publication"]).to eq("Publication")
  end
end
