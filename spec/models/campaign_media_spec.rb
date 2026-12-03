require "rails_helper"

RSpec.describe Campaign, "media", type: :model do
  let(:user) { create(:user) }
  let(:image_template) { create(:template, user: user, status: "approved", template_type: "IMAGE") }

  def build_campaign(template, **attributes)
    user.campaigns.new(template: template, name: "Pickup", default_parameters: { "body_1" => "Asha", "body_2" => "NW-1" }, **attributes)
  end

  it "does not ask for media on a text template" do
    campaign = build_campaign(create(:template, user: user, status: "approved"))

    expect(campaign).to be_valid
    expect(campaign.media_required?).to be(false)
  end

  it "requires media for a media template" do
    campaign = build_campaign(image_template)

    expect(campaign).not_to be_valid
    expect(campaign.errors[:media].join).to include("is required")
    expect(campaign.media_required?).to be(true)
  end

  it "accepts an uploaded image" do
    campaign = build_campaign(image_template)
    campaign.media.attach(MediaFiles.attachable(:png))

    expect(campaign).to be_valid
    campaign.save!
    expect(campaign.media_link).to start_with("http://example.com/rails/active_storage/blobs/proxy/")
    expect(campaign.media_payload[:filename]).to eq("sample.png")
  end

  it "accepts a public link" do
    campaign = build_campaign(image_template, media_url: "https://cdn.example.com/offer.jpg")

    expect(campaign).to be_valid
    expect(campaign.media_payload).to eq(link: "https://cdn.example.com/offer.jpg", filename: "offer.jpg")
  end

  it "rejects a PNG over 5MB and a file of the wrong type" do
    campaign = build_campaign(image_template)
    campaign.media.attach(MediaFiles.attachable(:png, bytes: 5.megabytes + 1))
    expect(campaign).not_to be_valid
    expect(campaign.errors[:media].join).to include("5MB or smaller")

    campaign = build_campaign(image_template)
    campaign.media.attach(MediaFiles.attachable(:mp4))
    expect(campaign).not_to be_valid
    expect(campaign.errors[:media].join).to include("PNG or JPEG")
  end

  it "checks the format that matches the template type" do
    video = create(:template, user: user, status: "approved", template_type: "VIDEO", name: "clip")
    document = create(:template, user: user, status: "approved", template_type: "DOCUMENT", name: "menu")

    expect(build_campaign(video, media_url: "https://cdn.example.com/clip.mp4")).to be_valid
    expect(build_campaign(video, media_url: "https://cdn.example.com/clip.png")).not_to be_valid
    expect(build_campaign(document, media_url: "https://cdn.example.com/menu.pdf")).to be_valid
    expect(build_campaign(document, media_url: "http://cdn.example.com/menu.pdf")).not_to be_valid
  end

  it "keeps the same message format across an A/B test" do
    other_image = create(:template, user: user, status: "approved", template_type: "IMAGE", name: "image_two")
    text = create(:template, user: user, status: "approved", name: "text_one")
    campaign = build_campaign(image_template, media_url: "https://cdn.example.com/a.png", variant_template: other_image)
    expect(campaign).to be_valid

    campaign.variant_template = text
    expect(campaign).not_to be_valid
    expect(campaign.errors[:variant_template].join).to include("same message format")
  end
end
