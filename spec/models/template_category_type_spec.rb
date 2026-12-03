require "rails_helper"

RSpec.describe Template, "types by category", type: :model do
  def build_for(category, type, **attributes)
    build(:template, category: category, template_type: type, footer_text: ("Reply STOP to opt out" if category == "MARKETING"), **attributes)
  end

  context "with the types that are live today" do
    it "accepts every live type for marketing and utility" do
      %w[MARKETING UTILITY].each do |category|
        Template::TEMPLATE_TYPES.each do |type|
          expect(build_for(category, type)).to be_valid, "#{type} should be valid for #{category}"
        end
      end
    end

    it "accepts only text for authentication" do
      expect(build_for("AUTHENTICATION", "TEXT")).to be_valid

      (Template::TEMPLATE_TYPES - %w[TEXT]).each do |type|
        template = build_for("AUTHENTICATION", type)
        expect(template).not_to be_valid, "#{type} must be rejected for authentication"
        expect(template.errors[:template_type].join).to include("not allowed for authentication templates")
        expect(template.errors[:template_type].join).to include("Meta allows text here")
      end
    end
  end

  context "once the later types ship" do
    before { stub_const("Template::TEMPLATE_TYPES", Template::TYPE_OPTIONS.keys.freeze) }

    it "accepts location for marketing and utility but not authentication" do
      expect(build_for("MARKETING", "LOCATION")).to be_valid
      expect(build_for("UTILITY", "LOCATION")).to be_valid
      expect(build_for("AUTHENTICATION", "LOCATION")).not_to be_valid
    end

    it "accepts carousel and limited time offer for marketing only" do
      %w[CAROUSEL LIMITED_TIME_OFFER].each do |type|
        expect(build_for("MARKETING", type)).to be_valid, "#{type} should be valid for marketing"
        %w[UTILITY AUTHENTICATION].each do |category|
          template = build_for(category, type)
          expect(template).not_to be_valid, "#{type} must be rejected for #{category}"
          expect(template.errors[:template_type]).to be_present
        end
      end
    end
  end

  it "rejects a category change that strands a media type" do
    template = create(:template, template_type: "IMAGE")

    expect(template.update(category: "AUTHENTICATION")).to be(false)
    expect(template.errors[:template_type]).to be_present
    expect(template.reload.category).to eq("UTILITY")
  end

  it "does not add a category-fit error on top of an unknown type" do
    template = build(:template, category: "AUTHENTICATION", template_type: "BANNER")

    expect(template).not_to be_valid
    expect(template.errors[:template_type].join).to include("not available yet")
    expect(template.errors[:template_type].join).not_to include("not allowed for")
  end

  describe "headers on authentication templates" do
    it "drops header text because authentication templates have no header" do
      template = create(:template, category: "AUTHENTICATION", header_text: "Your code")

      expect(template.header_text).to be_nil
      expect(template.header_allowed?).to be(false)
    end

    it "keeps header text on utility and marketing templates" do
      expect(create(:template, header_text: "Order update").header_text).to eq("Order update")
    end

    it "drops header text when a template moves to authentication" do
      template = create(:template, header_text: "Order update")
      template.update!(category: "AUTHENTICATION")

      expect(template.reload.header_text).to be_nil
    end
  end
end
