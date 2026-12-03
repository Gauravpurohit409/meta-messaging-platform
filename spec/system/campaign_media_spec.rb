require "rails_helper"

RSpec.describe "Campaign media", type: :system do
  let(:user) { create(:user) }
  let!(:template) { create(:template, user: user, status: "approved", template_type: "IMAGE", name: "festival_image") }

  before { login_as(user, scope: :user) }

  def fill_audience
    fill_in "audience_text", with: "919830001111"
    check "Everyone on this list agreed to receive WhatsApp messages from us"
    fill_in "consent_source_note", with: "Checkout form"
  end

  it "shows a required media field with a placeholder preview" do
    visit new_campaign_path(template_id: template.id)

    within("[data-testid='campaign-media']") do
      expect(page).to have_text("Image for this campaign")
      expect(page).to have_field("campaign_media")
      expect(page).to have_css("[data-media-placeholder='image']")
    end
  end

  it "blocks saving until media is added, then previews and saves it" do
    visit new_campaign_path(template_id: template.id)
    fill_audience

    click_button "Save draft"
    expect(page).to have_current_path(new_campaign_path(template_id: template.id))
    expect(page).to have_text("Add a file or paste a public link.")
    expect(Campaign.count).to eq(0)

    attach_file "campaign_media", MediaFiles.path(:jpg)
    within("[data-testid='campaign-media']") { expect(page).to have_css("img[src^='blob:']") }
    expect(page).to have_no_text("Add a file or paste a public link.")

    click_button "Save draft"

    expect(page).to have_text("Campaign saved as a draft")
    expect(Campaign.last.media).to be_attached
  end

  it "shows inline errors for a wrong format and an oversize file" do
    visit new_campaign_path(template_id: template.id)

    attach_file "campaign_media", MediaFiles.path(:mp4)
    expect(page).to have_text("Image must be PNG or JPEG.")

    attach_file "campaign_media", MediaFiles.path(:png, name: "big.png", bytes: 5.megabytes + 1)
    expect(page).to have_text("Image must be 5MB or smaller.")
  end

  it "accepts a public link with a live preview" do
    stub_remote_images
    visit new_campaign_path(template_id: template.id)
    fill_audience

    fill_in "campaign_media_url", with: "https://cdn.example.com/hamper.png"
    within("[data-testid='campaign-media']") { expect(page).to have_css("img[src='https://cdn.example.com/hamper.png']") }

    click_button "Save draft"

    expect(page).to have_text("Campaign saved as a draft")
    expect(Campaign.last.media_url).to eq("https://cdn.example.com/hamper.png")
  end

  it "does not ask for media on a text template" do
    text = create(:template, user: user, status: "approved", name: "plain_text")

    visit new_campaign_path(template_id: text.id)

    expect(page).to have_no_css("[data-testid='campaign-media']")
  end
end
