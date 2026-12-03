require "rails_helper"

RSpec.describe "Campaign media", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { create(:user) }
  let(:image_template) { create(:template, user: user, status: "approved", template_type: "IMAGE", name: "festival_image") }

  before { sign_in user }

  def campaign_params(template, **overrides)
    {
      campaign: { name: "Festival", template_id: template.id }.merge(overrides),
      audience_text: "919830001111",
      default_parameters: { "body_1" => "Asha", "body_2" => "NW-1" },
      consent_confirmed: "1",
      consent_source_note: "Checkout form"
    }
  end

  it "asks for media with a preview when the template is an image template" do
    get new_campaign_path(template_id: image_template.id)

    expect(response.body).to include('enctype="multipart/form-data"')
    expect(response.body).to include('name="campaign[media]"')
    expect(response.body).to include('name="campaign[media_url]"')
    expect(response.body).to include('data-testid="campaign-media-preview"')
    expect(response.body).to include("PNG or JPEG, up to 5MB")
  end

  it "does not show a media field for a text template" do
    text = create(:template, user: user, status: "approved", name: "plain_text")

    get new_campaign_path(template_id: text.id)

    expect(response.body).not_to include('name="campaign[media]"')
  end

  it "blocks saving without media and shows the error inline" do
    expect {
      post campaigns_path, params: campaign_params(image_template)
    }.not_to change(Campaign, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Media is required")
  end

  it "saves a draft with an uploaded image" do
    expect {
      post campaigns_path, params: campaign_params(image_template, media: MediaFiles.upload(:png, name: "hamper.png"))
    }.to change(Campaign, :count).by(1)

    campaign = Campaign.last
    expect(response).to redirect_to(campaign)
    expect(campaign.media).to be_attached
    expect(campaign.media_link).to include("/rails/active_storage/blobs/proxy/")
  end

  it "saves a draft with a public link" do
    post campaigns_path, params: campaign_params(image_template, media_url: "https://cdn.example.com/hamper.jpg")

    expect(Campaign.last.media_url).to eq("https://cdn.example.com/hamper.jpg")
    expect(response).to redirect_to(Campaign.last)
  end

  it "rejects a PNG over 5MB with an inline error" do
    post campaigns_path, params: campaign_params(image_template, media: MediaFiles.upload(:png, bytes: 5.megabytes + 1))

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Media must be 5MB or smaller")
    expect(Campaign.count).to eq(0)
  end

  it "rejects a file in the wrong format" do
    post campaigns_path, params: campaign_params(image_template, media: MediaFiles.upload(:pdf))

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Media must be PNG or JPEG for image templates")
  end

  it "rejects a link that is not a public https file of the right type" do
    post campaigns_path, params: campaign_params(image_template, media_url: "https://cdn.example.com/hamper.pdf")

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("must point to a PNG or JPEG file")
  end

  it "applies the video and document limits" do
    video = create(:template, user: user, status: "approved", template_type: "VIDEO", name: "clip_offer")
    document = create(:template, user: user, status: "approved", template_type: "DOCUMENT", name: "menu_offer")

    post campaigns_path, params: campaign_params(video, media: MediaFiles.upload(:mp4, bytes: 16.megabytes + 1))
    expect(response.body).to include("must be 16MB or smaller")

    post campaigns_path, params: campaign_params(document, media: MediaFiles.upload(:pdf))
    expect(response).to redirect_to(Campaign.last)
  end

  it "shows the saved media on the campaign page and refuses to launch without it" do
    post campaigns_path, params: campaign_params(image_template, media_url: "https://cdn.example.com/hamper.jpg")
    campaign = Campaign.last
    campaign.update_column(:media_url, nil)

    get campaign_path(campaign)
    expect(response.body).to include('data-media-placeholder="image"')

    post launch_campaign_path(campaign)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Media is required")
    expect(campaign.reload.status).to eq("draft")
  end

  it "launches a draft that has media" do
    post campaigns_path, params: campaign_params(image_template, media_url: "https://cdn.example.com/hamper.jpg")
    campaign = Campaign.last

    post launch_campaign_path(campaign)

    expect(response).to redirect_to(campaign)
    expect(campaign.reload.status).to eq("running")
  end
end
