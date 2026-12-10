# frozen_string_literal: true

require "spec_helper"

require "kaleidl"

RSpec.describe "the IHO LADL label-style profile" do
  it "loads and carries its style name" do
    path = File.expand_path("../../lib/metanorma/iho/label_style.lml", __dir__)
    profile = Kaleidl.load_profile(path)
    style = profile["instances"].find { |i| i["type"] == "LabelStyle" }
    expect(style["properties"]["name"]).to eq("Iho Label Style")
  end
end
