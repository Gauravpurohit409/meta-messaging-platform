require "rails_helper"

RSpec.describe "Template types by category", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { create(:user) }

  before { sign_in user }

  def template_params(**overrides)
    {
      name: "login_code",
      language: "en_US",
      category: "AUTHENTICATION",
      template_type: "TEXT",
      body: "Use {{1}} to log in. It works for ten minutes only.",
      example_values: { "body_1" => "123456" }
    }.merge(overrides)
  end

  def type_radio(type)
    response.body[/<input[^>]*value="#{type}"[^>]*>/]
  end

  describe "creating" do
    it "saves a text authentication template" do
      post templates_path, params: { template: template_params }

      expect(response).to redirect_to(user.templates.find_by!(name: "login_code"))
    end

    %w[IMAGE VIDEO DOCUMENT].each do |type|
      it "rejects a #{type.downcase} authentication template" do
        expect {
          post templates_path, params: { template: template_params(template_type: type, sample_media_url: "https://cdn.example.com/a.png") }
        }.not_to change(Template, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("not allowed for authentication templates")
      end
    end

    it "still allows media for utility and marketing" do
      post templates_path, params: { template: template_params(name: "order_photo", category: "UTILITY", template_type: "IMAGE", sample_media_url: "https://cdn.example.com/a.png") }
      post templates_path, params: { template: template_params(name: "promo_photo", category: "MARKETING", template_type: "VIDEO", footer_text: "Reply STOP to opt out", sample_media_url: "https://cdn.example.com/a.mp4") }

      expect(user.templates.pluck(:name, :template_type)).to contain_exactly([ "order_photo", "IMAGE" ], [ "promo_photo", "VIDEO" ])
    end

    it "ignores a header sent with an authentication template" do
      post templates_path, params: { template: template_params(header_text: "Your code") }

      expect(user.templates.find_by!(name: "login_code").header_text).to be_nil
    end
  end

  describe "editing" do
    it "refuses to move a media template to authentication" do
      template = create(:template, user: user, template_type: "IMAGE", sample_media_url: "https://cdn.example.com/a.png")

      patch template_path(template), params: { template: { category: "AUTHENTICATION", template_type: "IMAGE", body: template.body } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(template.reload.category).to eq("UTILITY")
    end
  end

  describe "the form" do
    it "leaves the live types open for a utility template" do
      get new_template_path

      %w[TEXT IMAGE VIDEO DOCUMENT].each { |type| expect(type_radio(type)).not_to include("disabled") }
      expect(response.body).to include("data-template-preview-type-rules-value")
    end

    it "greys out every media type and hides the header for an authentication template" do
      template = create(:template, user: user, category: "AUTHENTICATION")

      get edit_template_path(template)

      expect(type_radio("TEXT")).not_to include("disabled")
      %w[IMAGE VIDEO DOCUMENT].each { |type| expect(type_radio(type)).to include("disabled") }
      expect(response.body).to include("Not available for authentication templates")
      expect(response.body).to include("WhatsApp authentication templates have no header or media")
      expect(response.body[/<input[^>]*name="template\[header_text\]"[^>]*>/]).to include("disabled")
    end
  end
end
