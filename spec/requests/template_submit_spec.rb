require "rails_helper"

RSpec.describe "Submitting a template for review", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { create(:user) }
  let(:template) { create(:template, user: user) }

  before { sign_in user }

  def connect_account
    user.whatsapp_account.update!(demo_mode: false, waba_id: "111", phone_number_id: "222", access_token: "tok", connected_at: Time.current)
  end

  it "shows Pending on the page the submit redirects to, before any review job runs" do
    post submit_template_path(template)
    follow_redirect!

    expect(response).to have_http_status(:ok)
    expect(template.reload.status).to eq("pending")
    expect(response.body).to include(">Pending<")
    expect(response.body).to include("Pending demo review")
    expect(response.body).not_to include("Submit for review")
    expect(response.body).to include("The template is pending")
    expect(SimulateTemplateReviewJob).to have_been_enqueued
  end

  it "keeps the page from showing a stale cached draft" do
    get template_path(template)

    expect(response.body).to include('name="turbo-cache-control" content="no-preview"')
  end

  it "stays pending on the page when Meta accepts a live submission" do
    connect_account
    stub_graph_client do |stubs|
      stubs.post(%r{/111/message_templates\z}) { [ 200, graph_json, { "id" => "9001", "status" => "PENDING", "category" => "UTILITY" }.to_json ] }
    end

    post submit_template_path(template)
    follow_redirect!

    expect(template.reload.status).to eq("pending")
    expect(response.body).to include(">Pending<")
    expect(response.body).to include("Meta id 9001")
    expect(SimulateTemplateReviewJob).not_to have_been_enqueued
  end

  it "shows Meta's real error on the template page and keeps showing it on later visits" do
    connect_account
    stub_graph_client do |stubs|
      stubs.post(%r{/111/message_templates\z}) do
        [ 400, graph_json, graph_error("Invalid parameter", 100, subcode: 2388299, title: "Invalid parameter", details: "Body text has too many variables") ]
      end
    end

    post submit_template_path(template)

    expect(response).to redirect_to(template)
    expect(flash[:alert]).to include("Body text has too many variables")

    get template_path(template)

    expect(response.body).to include("The last submission did not go through")
    expect(response.body).to include("Body text has too many variables")
    expect(response.body).to include("subcode 2388299")
    expect(response.body).to include(">Draft<")
    expect(response.body).to include("Submit for review")
  end

  it "reports an unexpected failure on the page instead of a server error" do
    allow_any_instance_of(Meta::Client).to receive(:submit_template).and_raise(IOError, "boom")

    post submit_template_path(template)

    expect(response).to redirect_to(template)
    expect(flash[:alert]).to include("Something went wrong while submitting")
    expect(template.reload.status).to eq("draft")
  end
end
