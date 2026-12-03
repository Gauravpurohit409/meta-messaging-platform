require "rails_helper"

RSpec.describe Templates::ApplyStatus do
  let!(:template) do
    create(
      :template,
      template_type: "IMAGE",
      status: "pending",
      meta_template_id: "tpl_77",
      sample_media_url: "https://cdn.example.com/banner.png"
    )
  end

  it "keeps the template type and header format when Meta approves it" do
    described_class.call("value" => { "event" => "APPROVED", "message_template_id" => "tpl_77" })

    template.reload
    expect(template.status).to eq("approved")
    expect(template.template_type).to eq("IMAGE")
    expect(template.header_format).to eq("IMAGE")
    expect(template.sample_media_url).to eq("https://cdn.example.com/banner.png")
  end

  it "keeps them through a rejection, a pause, and a category change" do
    described_class.call("value" => { "event" => "REJECTED", "message_template_id" => "tpl_77", "reason" => "INVALID_FORMAT" })
    described_class.call("value" => { "event" => "PAUSED", "message_template_id" => "tpl_77", "message_template_category" => "UTILITY" })

    template.reload
    expect(template.status).to eq("paused")
    expect(template.category).to eq("UTILITY")
    expect([ template.template_type, template.header_format ]).to eq(%w[IMAGE IMAGE])
  end

  it "keeps an uploaded sample attached" do
    template.update!(sample_media_url: nil)
    template.sample_media.attach(MediaFiles.attachable(:png))

    described_class.call("value" => { "event" => "APPROVED", "message_template_id" => "tpl_77" })

    expect(template.reload.sample_media).to be_attached
    expect(template.header_format).to eq("IMAGE")
  end

  it "applies a status update that arrives as a webhook event" do
    event = WebhookEvent.create!(
      event_type: "message_template_status_update",
      payload: { "value" => { "event" => "APPROVED", "message_template_id" => "tpl_77", "message_template_name" => template.name } }
    )

    ProcessWebhookJob.perform_now(event.id)

    expect(template.reload).to have_attributes(status: "approved", template_type: "IMAGE", header_format: "IMAGE")
  end

  it "keeps the type through the demo review" do
    demo = create(:template, template_type: "DOCUMENT", status: "pending", sample_media_url: "https://cdn.example.com/menu.pdf")
    demo.user.whatsapp_account.update!(demo_mode: true)

    SimulateTemplateReviewJob.perform_now(demo.id)

    expect(demo.reload).to have_attributes(status: "approved", template_type: "DOCUMENT", header_format: "DOCUMENT")
  end
end
