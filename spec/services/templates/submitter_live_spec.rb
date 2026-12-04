require "rails_helper"

RSpec.describe Templates::Submitter, "against a connected desk" do
  let(:user) { create(:user) }
  let(:account) do
    user.whatsapp_account.tap do |record|
      record.update!(demo_mode: false, waba_id: "111", phone_number_id: "222", access_token: "tok", connected_at: Time.current)
    end
  end
  let(:template) { create(:template, user: user) }

  before { account }

  it "moves the template to pending when Meta accepts it, without queueing a demo review" do
    stub_graph_client do |stubs|
      stubs.post(%r{/111/message_templates\z}) { [ 200, graph_json, { "id" => "9001", "status" => "PENDING", "category" => "UTILITY" }.to_json ] }
    end

    expect {
      expect(described_class.call(template)).to be(true)
    }.not_to have_enqueued_job(SimulateTemplateReviewJob)

    template.reload
    expect(template.status).to eq("pending")
    expect(template.meta_template_id).to eq("9001")
    expect(template.submitted_at).to be_present
    expect(template.submission_error).to be_nil
  end

  it "keeps the draft and stores Meta's full reason when Meta rejects the submission" do
    stub_graph_client do |stubs|
      stubs.post(%r{/111/message_templates\z}) do
        [ 400, graph_json, graph_error("Invalid parameter", 100, subcode: 2388023, title: "Message template language is being deleted", details: "wait 4 weeks before recreating") ]
      end
    end

    expect(described_class.call(template)).to be(false)

    template.reload
    expect(template.status).to eq("draft")
    expect(template.errors.full_messages.join).to include("wait 4 weeks before recreating")
    expect(template.submission_error).to include("Message template language is being deleted")
    expect(template.submission_error).to include("code 100")
    expect(template.submission_error).to include("subcode 2388023")
    expect(template.submission_error).to include("trace AbCdEf123")
  end

  it "tells the owner to reconnect when Meta rejects the access token" do
    stub_graph_client do |stubs|
      stubs.post(%r{/111/message_templates\z}) { [ 401, graph_json, graph_error("Error validating access token: Session has expired", 190) ] }
    end

    expect(described_class.call(template)).to be(false)

    expect(template.reload.submission_error).to include("Reconnect")
    expect(account.reload.reconnect_required).to be(true)
  end

  it "reports a gateway page that is not JSON with its HTTP status" do
    stub_graph_client do |stubs|
      stubs.post(%r{/111/message_templates\z}) { [ 502, { "Content-Type" => "text/html" }, "<html>Bad gateway</html>" ] }
    end

    expect(described_class.call(template)).to be(false)

    expect(template.reload.submission_error).to include("HTTP 502")
  end

  it "records an unexpected failure instead of raising and leaves the draft alone" do
    allow_any_instance_of(Meta::Client).to receive(:submit_template).and_raise(NoMethodError, "undefined method 'x' for nil")

    expect(described_class.call(template)).to be(false)

    template.reload
    expect(template.status).to eq("draft")
    expect(template.submission_error).to include("NoMethodError")
    expect(template.errors.full_messages.join).to include("Something went wrong while submitting")
  end

  it "clears an earlier error once a later submission succeeds" do
    template.update!(submission_error: "Invalid parameter")
    stub_graph_client do |stubs|
      stubs.post(%r{/111/message_templates\z}) { [ 200, graph_json, { "id" => "9001", "status" => "PENDING" }.to_json ] }
    end

    expect(described_class.call(template)).to be(true)

    expect(template.reload.submission_error).to be_nil
  end

  it "does not pretend to submit for a restricted account" do
    account.update!(restricted: true)

    expect(described_class.call(template)).to be(false)

    template.reload
    expect(template.status).to eq("draft")
    expect(template.meta_template_id).to be_nil
    expect(template.submission_error).to include("restricted")
  end

  it "keeps the Meta category only when it fits the template type" do
    template = create(:template, user: user, template_type: "IMAGE", sample_media_url: "https://cdn.example.com/hamper.png")
    allow_any_instance_of(Meta::Client).to receive(:upload_header_sample).and_return("4:handle")
    stub_graph_client do |stubs|
      stubs.post(%r{/111/message_templates\z}) { [ 200, graph_json, { "id" => "9002", "status" => "PENDING", "category" => "AUTHENTICATION" }.to_json ] }
    end

    expect(described_class.call(template)).to be(true)

    expect(template.reload.status).to eq("pending")
    expect(template.category).to eq("UTILITY")
  end
end

RSpec.describe Templates::Submitter, "in demo mode" do
  it "still reviews the template when the queue is unreachable" do
    template = create(:template)
    allow(SimulateTemplateReviewJob).to receive(:set).and_raise(StandardError, "Redis is down")

    expect(described_class.call(template)).to be(true)

    expect(template.reload.status).to eq("approved")
  end

  it "reviews in about three seconds" do
    template = create(:template)

    expect { described_class.call(template) }.to have_enqueued_job(SimulateTemplateReviewJob).at(a_value_within(1.second).of(3.seconds.from_now))
  end
end
