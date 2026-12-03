require "rails_helper"

RSpec.describe "Template types", type: :system do
  let(:user) { create(:user) }

  before { login_as(user, scope: :user) }

  def choose_type(label)
    find("label", text: /\A#{label}/, match: :first).click
  end

  it "shows only the body for a text template and a media placeholder for the media types" do
    visit new_template_path
    fill_in "Body", with: "Hi {{1}}, your order {{2}} is ready for pickup."

    within("[data-testid='preview-media']", visible: :all) { expect(page).not_to have_css("[data-media-placeholder]") }
    expect(page).to have_field("Header", disabled: false)
    expect(page).to have_no_text("Sample header media")

    choose_type("Image")
    expect(page).to have_text("Sample header media")
    expect(page).to have_no_field("Header", disabled: false)
    within("[data-testid='preview-media']") { expect(page).to have_css("[data-media-placeholder='image']") }

    choose_type("Video")
    within("[data-testid='preview-media']") { expect(page).to have_css("[data-media-placeholder='video']") }

    choose_type("Document")
    within("[data-testid='preview-media']") { expect(page).to have_css("[data-media-placeholder='document']") }

    choose_type("Text")
    expect(page).to have_no_text("Sample header media")
    expect(page).to have_no_css("[data-testid='preview-media']")
    expect(page).to have_field("Header", disabled: false)
  end

  it "keeps the later types disabled" do
    visit new_template_path

    %w[LOCATION CAROUSEL LIMITED_TIME_OFFER].each do |type|
      expect(page).to have_css("input[type=radio][value=#{type}][disabled]", visible: :all)
    end
  end

  it "previews an uploaded image above the body and saves it" do
    visit new_template_path
    fill_in "Template name", with: "festival_offer"
    choose_type("Image")
    fill_in "Body", with: "Hi {{1}}, our festival hamper is back this week."
    fill_in "Sample for body {{1}}", with: "Asha"

    attach_file "template_sample_media", MediaFiles.path(:png)
    within("[data-testid='preview-media']") { expect(page).to have_css("img[src^='blob:']") }

    click_button "Save draft"

    expect(page).to have_text("Draft saved")
    template = user.templates.find_by!(name: "festival_offer")
    expect(template.template_type).to eq("IMAGE")
    expect(template.sample_media).to be_attached
  end

  it "previews an image link and saves it" do
    stub_remote_images
    visit new_template_path
    fill_in "Template name", with: "festival_link"
    choose_type("Image")
    fill_in "Body", with: "Our festival hamper is back this week, come and see."
    fill_in "template_sample_media_url", with: "https://cdn.example.com/hamper.png"

    within("[data-testid='preview-media']") { expect(page).to have_css("img[src='https://cdn.example.com/hamper.png']") }

    click_button "Save draft"

    expect(page).to have_text("Draft saved")
    expect(user.templates.find_by!(name: "festival_link").sample_media_url).to eq("https://cdn.example.com/hamper.png")
  end

  it "flags a wrong format, an oversize file, and a bad link before submitting" do
    visit new_template_path
    choose_type("Image")

    attach_file "template_sample_media", MediaFiles.path(:pdf)
    expect(page).to have_text("Image must be PNG or JPEG.")

    attach_file "template_sample_media", MediaFiles.path(:png, name: "big.png", bytes: 5.megabytes + 1)
    expect(page).to have_text("Image must be 5MB or smaller.")

    fill_in "template_sample_media_url", with: "http://cdn.example.com/banner.png"
    expect(page).to have_text("The link must be a public https address.")

    fill_in "template_sample_media_url", with: "https://cdn.example.com/banner.gif"
    expect(page).to have_text("The link must point to a PNG or JPEG file")

    fill_in "template_sample_media_url", with: "https://cdn.example.com/banner.png"
    expect(page).to have_no_text("must point to")
  end

  describe "template type by category" do
    def choose_category(label)
      find("label", text: /\A#{label}/, match: :first).click
    end

    def type_radio(value)
      find("input[type=radio][value=#{value}]", visible: :all)
    end

    it "disables the media types for authentication and hides the header and media fields" do
      visit new_template_path
      fill_in "Header", with: "Order update"

      choose_category("Authentication")

      %w[IMAGE VIDEO DOCUMENT].each { |type| expect(type_radio(type)).to be_disabled }
      expect(type_radio("TEXT")).not_to be_disabled
      expect(page).to have_no_field("Header", disabled: false)
      expect(page).to have_no_text("Sample header media")
      expect(page).to have_text("WhatsApp authentication templates have no header or media")
      expect(page).to have_text("Not available for authentication templates", minimum: 3)
      within(".lg\\:sticky") { expect(page).to have_no_css("p.font-semibold", text: "Order update") }
    end

    it "resets a chosen media type to text when the category stops allowing it" do
      visit new_template_path
      choose_type("Image")
      expect(page).to have_text("Sample header media")

      choose_category("Authentication")

      expect(type_radio("TEXT")).to be_checked
      expect(page).to have_no_text("Sample header media")
      expect(page).to have_no_css("[data-testid='preview-media']")

      choose_category("Marketing")

      %w[IMAGE VIDEO DOCUMENT].each { |type| expect(type_radio(type)).not_to be_disabled }
      expect(page).to have_field("Header", disabled: false)
      expect(page).to have_no_text("Not available for")
      %w[LOCATION CAROUSEL LIMITED_TIME_OFFER].each { |type| expect(type_radio(type)).to be_disabled }
    end

    it "keeps the media type when switching between utility and marketing" do
      visit new_template_path
      choose_type("Video")

      choose_category("Marketing")
      expect(type_radio("VIDEO")).to be_checked

      choose_category("Utility")
      expect(type_radio("VIDEO")).to be_checked
      expect(page).to have_text("Sample header media")
    end

    it "saves an authentication template as text after a media type was picked first" do
      visit new_template_path
      fill_in "Template name", with: "login_code"
      choose_type("Image")
      choose_category("Authentication")
      fill_in "Body", with: "Use {{1}} to log in. It works for ten minutes only."
      fill_in "Sample for body {{1}}", with: "123456"

      click_button "Save draft"

      expect(page).to have_text("Draft saved")
      expect(user.templates.find_by!(name: "login_code")).to have_attributes(category: "AUTHENTICATION", template_type: "TEXT", header_format: nil)
    end
  end
end
