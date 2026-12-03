require "rails_helper"

RSpec.describe TemplateTypeRules do
  it "covers exactly the categories Meta offers" do
    expect(described_class::ALLOWED.keys).to match_array(Template::CATEGORIES)
  end

  it "only knows template types the form can show" do
    known = Template::TYPE_OPTIONS.keys
    expect(described_class::ALLOWED.values.flatten.uniq - known).to be_empty
    expect(known - described_class::ALLOWED.values.flatten).to be_empty
  end

  it "gives authentication templates text only, with no header" do
    expect(described_class.allowed_types("AUTHENTICATION")).to eq(%w[TEXT])
    expect(described_class.header_allowed?("AUTHENTICATION")).to be(false)
    (Template::TYPE_OPTIONS.keys - %w[TEXT]).each do |type|
      expect(described_class.allowed?("AUTHENTICATION", type)).to be(false), "#{type} must not be allowed"
    end
  end

  it "lets marketing use every type" do
    expect(described_class.allowed_types("MARKETING")).to match_array(Template::TYPE_OPTIONS.keys)
    expect(described_class.header_allowed?("MARKETING")).to be(true)
  end

  it "keeps carousel and limited time offer out of utility" do
    expect(described_class.allowed_types("UTILITY")).to match_array(%w[TEXT IMAGE VIDEO DOCUMENT LOCATION])
    expect(described_class.allowed?("UTILITY", "CAROUSEL")).to be(false)
    expect(described_class.allowed?("UTILITY", "LIMITED_TIME_OFFER")).to be(false)
    expect(described_class.header_allowed?("UTILITY")).to be(true)
  end

  it "allows nothing for an unknown category or type" do
    expect(described_class.allowed_types("PROMO")).to eq([])
    expect(described_class.allowed?("MARKETING", "BANNER")).to be(false)
    expect(described_class.allowed?(nil, "TEXT")).to be(false)
  end

  it "describes the allowed types in a sentence" do
    expect(described_class.allowed_sentence("AUTHENTICATION")).to eq("text")
    expect(described_class.allowed_sentence("UTILITY")).to eq("text, image, video, document, or location")
  end

  it "hands the form a map keyed by category" do
    rules = Template.type_rules_for_client

    expect(rules["AUTHENTICATION"]).to eq(label: "Authentication", types: %w[TEXT], header: false)
    expect(rules["UTILITY"]).to include(label: "Utility", header: true)
    expect(rules["MARKETING"][:types]).to include("CAROUSEL", "LIMITED_TIME_OFFER")
  end
end
