require "rails_helper"
require Rails.root.join("db/migrate/20261203120000_reset_authentication_templates_to_text")

RSpec.describe ResetAuthenticationTemplatesToText do
  let(:user) { create(:user) }

  def stale_template(**columns)
    create(:template, user: user).tap do |template|
      template.update_columns({ category: "AUTHENTICATION" }.merge(columns))
    end
  end

  it "turns stranded authentication media templates back into text templates" do
    image = stale_template(template_type: "IMAGE", header_format: "IMAGE", sample_media_url: "https://cdn.example.com/a.png")
    headed = stale_template(header_text: "Your code")

    ActiveRecord::Migration.suppress_messages { described_class.new.up }

    expect(image.reload).to have_attributes(template_type: "TEXT", header_format: nil, sample_media_url: nil)
    expect(headed.reload.header_text).to be_nil
    expect(image).to be_valid
  end

  it "leaves every other template alone" do
    media = create(:template, user: user, template_type: "VIDEO", sample_media_url: "https://cdn.example.com/a.mp4")
    marketing = create(:template, user: user, category: "MARKETING", footer_text: "Reply STOP", template_type: "IMAGE",
      sample_media_url: "https://cdn.example.com/a.png")

    ActiveRecord::Migration.suppress_messages { described_class.new.up }

    expect(media.reload.template_type).to eq("VIDEO")
    expect(marketing.reload.template_type).to eq("IMAGE")
  end
end
