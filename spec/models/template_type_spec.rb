require "rails_helper"

RSpec.describe Template, "types and sample media", type: :model do
  it "defaults to a text template with no header format" do
    template = create(:template)

    expect(template.template_type).to eq("TEXT")
    expect(template.header_format).to be_nil
    expect(template.media_type?).to be(false)
  end

  it "stores the header format for each media type" do
    %w[IMAGE VIDEO DOCUMENT].each_with_index do |type, index|
      template = create(:template, name: "media_#{index}", template_type: type)
      expect(template.header_format).to eq(type)
      expect(template.media_type?).to be(true)
    end
  end

  it "only accepts the four launch types" do
    expect(build(:template, template_type: "IMAGE")).to be_valid

    %w[LOCATION CAROUSEL LIMITED_TIME_OFFER BANNER].each do |type|
      template = build(:template, template_type: type)
      expect(template).not_to be_valid
      expect(template.errors[:template_type]).to be_present
    end
  end

  it "lists the later types as disabled options" do
    expect(Template::TYPE_OPTIONS.values_at("LOCATION", "CAROUSEL", "LIMITED_TIME_OFFER").map { |option| option[:enabled] }).to all(be(false))
    expect(Template::TEMPLATE_TYPES).to eq(%w[TEXT IMAGE VIDEO DOCUMENT])
  end

  it "drops the text header once a template becomes a media template" do
    template = create(:template, header_text: "Hello there")
    template.update!(template_type: "IMAGE")

    expect(template.reload.header_text).to be_nil
  end

  describe "sample media" do
    it "lets a draft be saved without a sample but not submitted" do
      template = create(:template, template_type: "IMAGE")

      expect(template).to be_valid
      expect(template.valid?(:submit)).to be(false)
      expect(template.errors[:sample_media].join).to include("is required")
    end

    it "accepts an uploaded PNG, JPEG, MP4, or PDF that fits the type" do
      {
        "IMAGE" => [ :png, :jpg ],
        "VIDEO" => [ :mp4 ],
        "DOCUMENT" => [ :pdf ]
      }.each do |type, kinds|
        kinds.each do |kind|
          template = build(:template, template_type: type)
          template.sample_media.attach(MediaFiles.attachable(kind))
          expect(template).to be_valid, "#{kind} should fit #{type}: #{template.errors.full_messages}"
          expect(template.valid?(:submit)).to be(true)
        end
      end
    end

    it "rejects a file in the wrong format" do
      template = build(:template, template_type: "IMAGE")
      template.sample_media.attach(MediaFiles.attachable(:pdf))

      expect(template).not_to be_valid
      expect(template.errors[:sample_media].join).to include("must be PNG or JPEG")
    end

    it "rejects an image over 5MB" do
      template = build(:template, template_type: "IMAGE")
      template.sample_media.attach(MediaFiles.attachable(:png, bytes: 5.megabytes + 1))

      expect(template).not_to be_valid
      expect(template.errors[:sample_media].join).to include("5MB or smaller")
    end

    it "rejects a video over 16MB" do
      template = build(:template, template_type: "VIDEO")
      template.sample_media.attach(MediaFiles.attachable(:mp4, bytes: 16.megabytes + 1))

      expect(template).not_to be_valid
      expect(template.errors[:sample_media].join).to include("16MB or smaller")
    end

    it "trusts the file contents over the file name" do
      template = build(:template, template_type: "IMAGE")
      template.sample_media.attach(MediaFiles.attachable(:txt, name: "banner.png"))

      expect(template).not_to be_valid
    end

    it "accepts a public https link with the right extension" do
      template = build(:template, template_type: "IMAGE", sample_media_url: "https://cdn.example.com/banner.PNG?v=2")

      expect(template).to be_valid
      expect(template.valid?(:submit)).to be(true)
      expect(template.sample_media_link).to eq("https://cdn.example.com/banner.PNG?v=2")
    end

    it "rejects links that are not https, not a file of the right type, or not links at all" do
      {
        "http://cdn.example.com/banner.png" => "public https link",
        "https://cdn.example.com/banner.gif" => "PNG or JPEG",
        "https://cdn.example.com/banner" => "PNG or JPEG",
        "not a link" => "valid link"
      }.each do |link, message|
        template = build(:template, template_type: "IMAGE", sample_media_url: link)
        expect(template).not_to be_valid
        expect(template.errors[:sample_media_url].join).to include(message)
      end
    end

    it "prefers a new upload over a leftover link" do
      template = build(:template, template_type: "IMAGE", sample_media_url: "https://cdn.example.com/old.png")
      template.sample_media.attach(MediaFiles.attachable(:png))
      template.valid?

      expect(template.sample_media_url).to be_nil
    end

    it "builds a link Meta can fetch for an upload" do
      template = create(:template, template_type: "IMAGE")
      template.sample_media.attach(MediaFiles.attachable(:png))

      expect(template.sample_media_link).to start_with("http://example.com/rails/active_storage/blobs/proxy/")
    end

    it "does not check the sample when a text template is saved" do
      template = build(:template, template_type: "TEXT", sample_media_url: "ftp://nonsense")

      expect(template).to be_valid
      expect(template.sample_media_url).to be_nil
    end
  end
end
