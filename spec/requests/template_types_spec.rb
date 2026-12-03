require "rails_helper"

RSpec.describe "Template types", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { create(:user) }

  before { sign_in user }

  def template_params(**overrides)
    {
      name: "festival_offer",
      language: "en_US",
      category: "UTILITY",
      template_type: "IMAGE",
      body: "Hi {{1}}, our festival hamper is back this week.",
      example_values: { "body_1" => "Asha" }
    }.merge(overrides)
  end

  it "offers the four launch types and shows the later ones disabled" do
    get new_template_path

    expect(response).to have_http_status(:ok)
    %w[TEXT IMAGE VIDEO DOCUMENT].each do |type|
      expect(response.body).to match(/<input[^>]*value="#{type}"[^>]*>/)
      expect(response.body).not_to match(/<input[^>]*disabled[^>]*value="#{type}"/)
    end
    %w[LOCATION CAROUSEL LIMITED_TIME_OFFER].each do |type|
      expect(response.body).to match(/<input[^>]*disabled[^>]*value="#{type}"|<input[^>]*value="#{type}"[^>]*disabled/)
    end
    expect(response.body).to include("Sample header media")
    expect(response.body).to include('enctype="multipart/form-data"')
  end

  it "saves a text template by default" do
    post templates_path, params: { template: template_params(template_type: nil) }

    template = user.templates.find_by!(name: "festival_offer")
    expect(template.template_type).to eq("TEXT")
    expect(template.header_format).to be_nil
  end

  it "saves an image template with a sample link" do
    post templates_path, params: { template: template_params(sample_media_url: "https://cdn.example.com/hamper.png") }

    template = user.templates.find_by!(name: "festival_offer")
    expect(response).to redirect_to(template)
    expect(template).to have_attributes(template_type: "IMAGE", header_format: "IMAGE", sample_media_url: "https://cdn.example.com/hamper.png")
  end

  it "saves a document template with an uploaded sample" do
    post templates_path, params: { template: template_params(template_type: "DOCUMENT", sample_media: MediaFiles.upload(:pdf, name: "menu.pdf")) }

    template = user.templates.find_by!(name: "festival_offer")
    expect(response).to redirect_to(template)
    expect(template.sample_media).to be_attached
    expect(template.sample_media.filename.to_s).to eq("menu.pdf")
  end

  it "shows inline errors for a sample in the wrong format or too large" do
    post templates_path, params: { template: template_params(sample_media: MediaFiles.upload(:pdf)) }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Sample media must be PNG or JPEG for image templates")
    expect(user.templates.count).to eq(0)

    post templates_path, params: { template: template_params(sample_media: MediaFiles.upload(:png, bytes: 5.megabytes + 1)) }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("must be 5MB or smaller")
  end

  it "rejects a sample link that is not a public https image" do
    post templates_path, params: { template: template_params(sample_media_url: "http://cdn.example.com/hamper.png") }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("must be a public https link")
  end

  it "refuses a type that is not available yet" do
    post templates_path, params: { template: template_params(template_type: "CAROUSEL") }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Template type is not available yet")
  end

  it "does not submit a media template to Meta until it has a sample" do
    template = create(:template, user: user, template_type: "IMAGE")

    post submit_template_path(template)

    expect(response).to redirect_to(template)
    expect(flash[:alert]).to include("Sample media is required")
    expect(template.reload.status).to eq("draft")
  end

  it "switches an upload to a link when editing" do
    template = create(:template, user: user, template_type: "IMAGE")
    template.sample_media.attach(MediaFiles.attachable(:png))

    patch template_path(template), params: { template: { template_type: "IMAGE", sample_media_url: "https://cdn.example.com/new.jpg" } }

    expect(response).to redirect_to(template)
    expect(template.reload.sample_media_url).to eq("https://cdn.example.com/new.jpg")
    perform_enqueued_jobs
    expect(template.reload.sample_media).not_to be_attached
  end

  it "keeps the current upload when editing other fields" do
    template = create(:template, user: user, template_type: "IMAGE")
    template.sample_media.attach(MediaFiles.attachable(:png))

    patch template_path(template), params: { template: { template_type: "IMAGE", name: template.name, footer_text: "See you soon" } }

    expect(template.reload.sample_media).to be_attached
    expect(template.footer_text).to eq("See you soon")
  end

  it "shows the type and a media placeholder on the template page" do
    template = create(:template, user: user, template_type: "VIDEO", sample_media_url: "https://cdn.example.com/clip.mp4")

    get template_path(template)

    expect(response.body).to include("Video")
    expect(response.body).to include('data-media-placeholder="video"')
    expect(response.body).to include("clip.mp4")
  end

  it "shows an image sample above the body" do
    template = create(:template, user: user, template_type: "IMAGE", sample_media_url: "https://cdn.example.com/hamper.png")

    get template_path(template)

    expect(response.body).to include('src="https://cdn.example.com/hamper.png"')
  end

  it "copies the type and the uploaded sample when duplicating" do
    template = create(:template, user: user, template_type: "IMAGE", status: "approved")
    template.sample_media.attach(MediaFiles.attachable(:png))

    post duplicate_template_path(template)

    copy = user.templates.order(:id).last
    expect(copy).not_to eq(template)
    expect(copy.template_type).to eq("IMAGE")
    expect(copy.sample_media).to be_attached
  end

  it "lists the type on the desk" do
    create(:template, user: user, name: "hamper_clip", template_type: "VIDEO")

    get templates_path

    expect(response.body).to include("Video")
  end
end
