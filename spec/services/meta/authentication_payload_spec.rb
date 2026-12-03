require "rails_helper"

RSpec.describe "Meta payloads for authentication templates" do
  def forced_template(type: "IMAGE", **attributes)
    # Skips validation on purpose: the builders must not emit a header even
    # if a stale or hand-edited record still carries one.
    Template.new(
      name: "login_code", language: "en_US", category: "AUTHENTICATION", template_type: type,
      header_format: (type if Template::MEDIA_TYPES.include?(type)), header_text: "Your code",
      sample_media_url: "https://cdn.example.com/banner.png",
      body: "{{1}} is your verification code.", footer_text: "This code expires in 10 minutes.",
      example_values: { "body_1" => "123456", "header_1" => "x" }, buttons: [], **attributes
    )
  end

  def types(payload)
    payload.fetch(:components).map { |component| component[:type] }
  end

  describe Meta::TemplatePayload do
    it "never emits a media header" do
      expect(types(described_class.build(forced_template(type: "IMAGE")))).to eq(%w[BODY FOOTER])
    end

    it "never emits a text header" do
      expect(types(described_class.build(forced_template(type: "TEXT")))).to eq(%w[BODY FOOTER])
    end

    it "never emits a header after a normal save either" do
      template = create(:template, category: "AUTHENTICATION", header_text: "Your code")

      expect(types(described_class.build(template))).not_to include("HEADER")
    end

    it "still emits headers for utility and marketing" do
      expect(types(described_class.build(create(:template, header_text: "Order update")))).to eq(%w[HEADER BODY])
    end
  end

  describe Meta::MessagePayload do
    it "sends no header component for an authentication template" do
      payload = described_class.build(
        template: forced_template(type: "IMAGE", header_text: "Hi {{1}}"),
        to: "+919876543210",
        parameters: { "body_1" => "123456", "header_1" => "x" },
        media: { link: "https://cdn.example.com/banner.png" }
      )

      expect(payload.dig(:template, :components).map { |component| component[:type] }).to eq(%w[body])
    end
  end
end
