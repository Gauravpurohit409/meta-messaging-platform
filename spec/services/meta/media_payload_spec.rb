require "rails_helper"

RSpec.describe "Meta payloads for media templates" do
  def media_template(type, **attributes)
    Template.new(
      name: "festival_offer", language: "en_US", category: "MARKETING", template_type: type,
      body: "Hi {{1}}, our festival hamper is back this week.", footer_text: "Reply STOP to opt out",
      example_values: { "body_1" => "Asha" }, buttons: [], **attributes
    ).tap(&:valid?)
  end

  describe Meta::TemplatePayload do
    it "leaves a text template without a media header" do
      payload = described_class.build(media_template("TEXT"))

      expect(payload[:components].map { |component| component[:type] }).to eq(%w[BODY FOOTER])
    end

    { "IMAGE" => "banner.png", "VIDEO" => "clip.mp4", "DOCUMENT" => "menu.pdf" }.each do |type, file|
      it "adds a #{type} header with an example for the sample link" do
        template = media_template(type, sample_media_url: "https://cdn.example.com/#{file}")

        payload = described_class.build(template)
        header = payload[:components].first

        expect(payload[:components].map { |component| component[:type] }).to eq(%w[HEADER BODY FOOTER])
        expect(header).to eq(
          type: "HEADER",
          format: type,
          example: { header_handle: [ "https://cdn.example.com/#{file}" ] }
        )
      end
    end

    it "prefers the handle Meta returned from its upload API" do
      template = media_template("IMAGE", sample_media_url: "https://cdn.example.com/banner.png")

      header = described_class.build(template, header_handle: "4::abc123").fetch(:components).first

      expect(header[:example]).to eq(header_handle: [ "4::abc123" ])
    end
  end

  describe Meta::MessagePayload do
    let(:parameters) { { "body_1" => "Asha" } }

    it "passes an image as the header parameter, ahead of the body" do
      payload = described_class.build(
        template: media_template("IMAGE"), to: "919830001111", parameters: parameters,
        media: { link: "https://cdn.example.com/offer.jpg", filename: "offer.jpg" }
      )

      components = payload[:template][:components]
      expect(components.first).to eq(
        type: "header",
        parameters: [ { type: "image", image: { link: "https://cdn.example.com/offer.jpg" } } ]
      )
      expect(components.second[:type]).to eq("body")
    end

    it "passes a video link" do
      payload = described_class.build(
        template: media_template("VIDEO"), to: "919830001111", parameters: parameters,
        media: { link: "https://cdn.example.com/clip.mp4" }
      )

      expect(payload[:template][:components].first[:parameters]).to eq([ { type: "video", video: { link: "https://cdn.example.com/clip.mp4" } } ])
    end

    it "passes a document link with its file name" do
      payload = described_class.build(
        template: media_template("DOCUMENT"), to: "919830001111", parameters: parameters,
        media: { link: "https://cdn.example.com/menu.pdf", filename: "menu.pdf" }
      )

      expect(payload[:template][:components].first[:parameters]).to eq(
        [ { type: "document", document: { link: "https://cdn.example.com/menu.pdf", filename: "menu.pdf" } } ]
      )
    end

    it "adds no header for a text template" do
      payload = described_class.build(template: media_template("TEXT"), to: "919830001111", parameters: parameters)

      expect(payload[:template][:components].map { |component| component[:type] }).to eq(%w[body])
    end
  end

  describe Meta::Client do
    let(:user) { create(:user) }
    let(:account) do
      user.whatsapp_account.tap do |record|
        record.update!(demo_mode: false, waba_id: "111", phone_number_id: "222", access_token: "tok")
      end
    end
    let(:client) { described_class.new(account) }

    it "submits the template with the uploaded sample's handle" do
      template = create(:template, user: user, template_type: "IMAGE", sample_media_url: "https://cdn.example.com/banner.png")
      allow(Meta::AppConfig).to receive(:app_id).and_return("999")
      allow(Meta::HeaderSample).to receive(:call).with(template).and_return(
        Meta::HeaderSample::Sample.new(data: "png-bytes", content_type: "image/png", filename: "banner.png")
      )
      uploads = []
      allow(client).to receive(:post) do |path, body, **options|
        uploads << [ path, body, options ]
        path.end_with?("/uploads") ? { "id" => "upload:abc" } : { "id" => "tpl_1", "status" => "PENDING" }
      end
      upload_response = instance_double(Faraday::Response, success?: true, body: { "h" => "4::handle" })
      upload_connection = instance_double(Faraday::Connection)
      allow(upload_connection).to receive(:post).with("upload:abc", "png-bytes").and_return(upload_response)
      allow(client).to receive(:upload_connection).and_return(upload_connection)

      client.submit_template(template)

      expect(uploads.first[0]).to eq("999/uploads")
      expect(uploads.first[2][:params]).to include(file_name: "banner.png", file_length: 9, file_type: "image/png")
      header = uploads.last[1][:components].first
      expect(header).to eq(type: "HEADER", format: "IMAGE", example: { header_handle: [ "4::handle" ] })
    end

    it "asks for META_APP_ID before uploading a sample" do
      template = create(:template, user: user, template_type: "IMAGE", sample_media_url: "https://cdn.example.com/banner.png")
      allow(Meta::AppConfig).to receive(:app_id).and_return(nil)

      expect { client.submit_template(template) }.to raise_error(Meta::Client::Error, /META_APP_ID/)
    end

    it "sends the media with the message" do
      template = create(:template, user: user, template_type: "IMAGE")
      captured = nil
      allow(client).to receive(:post) { |_path, body| captured = body; {} }

      client.send_template_message(
        to: "919830001111", template: template, parameters: { "body_1" => "A", "body_2" => "B" },
        media: { link: "https://cdn.example.com/offer.jpg" }
      )

      expect(captured[:template][:components].first[:parameters].first[:image][:link]).to eq("https://cdn.example.com/offer.jpg")
    end
  end
end
