require "rails_helper"

RSpec.describe "Connection page", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { create(:user) }
  let(:account) { user.whatsapp_account }

  around do |example|
    keys = %w[META_APP_ID META_EMBEDDED_SIGNUP_CONFIG_ID META_APP_SECRET]
    saved = keys.to_h { |key| [ key, ENV[key] ] }
    ENV["META_APP_ID"] = "1234567890"
    ENV["META_EMBEDDED_SIGNUP_CONFIG_ID"] = "987654321"
    ENV["META_APP_SECRET"] = "app-secret"
    example.run
  ensure
    saved.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end

  before { sign_in user }

  it "keeps manual credentials available in demo mode and hides the verify token" do
    get settings_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("System user token")
    expect(response.body).to include("Demo mode")
    expect(response.body).not_to include("Verify token")
    expect(response.body).not_to include(account.verify_token)
  end

  it "offers Embedded Signup to a fresh demo account and explains that connecting turns demo mode off" do
    expect(account.demo_mode).to be(true)

    get settings_path

    expect(response.body).to include("Connect with Meta")
    expect(response.body).to include('data-controller="embedded-signup"')
    expect(response.body).to include('data-embedded-signup-app-id-value="1234567890"')
    expect(response.body).to include("turns demo mode off")
    expect(response.body).not_to include("Disconnect")
  end

  it "shows Demo mode as a disabled checkbox with a hint instead of one that snaps back" do
    get settings_path

    checkbox = response.body[/<input[^>]*type="checkbox"[^>]*id="whatsapp_account_demo_mode"[^>]*>/]
    expect(checkbox).to include("disabled")
    expect(checkbox).to include("checked")
    expect(response.body).to include("cannot be unticked by hand")
  end

  it "leaves a live desk without a demo mode field and offers Disconnect" do
    account.update!(demo_mode: false, waba_id: "111", phone_number_id: "222", access_token: "tok")

    get settings_path

    expect(response.body).not_to include("whatsapp_account[demo_mode]")
    expect(response.body).to include("Demo mode is off")
    expect(response.body).to include("Disconnect")
  end

  it "saves a pasted token while demo mode stays on" do
    patch settings_path, params: {
      whatsapp_account: {
        demo_mode: "1",
        waba_id: "111",
        phone_number_id: "222",
        display_phone: "+1 555 0100",
        access_token: "demo-token"
      }
    }

    expect(response).to redirect_to(settings_path)
    expect(account.reload.demo_mode).to be(true)
    expect(account.access_token).to eq("demo-token")
    expect(account.display_phone).to eq("+1 555 0100")
  end

  it "refuses to go live by pasting a token" do
    patch settings_path, params: {
      whatsapp_account: { demo_mode: "0", waba_id: "111", phone_number_id: "222", access_token: "pasted" }
    }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Embedded Signup")
    expect(account.reload.demo_mode).to be(true)
    expect(account.access_token).not_to eq("pasted")
  end

  it "shows a connected desk's account details and replaces Connect with Disconnect" do
    account.update!(
      demo_mode: false, waba_id: "111222333", phone_number_id: "444555666", access_token: "tok",
      display_phone: "+1 555 0100", business_name: "Northwind Grocery",
      connected_at: Time.zone.parse("2026-12-04 10:00"), subscribed_at: Time.zone.parse("2026-12-04 10:00")
    )

    get settings_path

    expect(response.body).to include('data-connection-state="connected"')
    expect(response.body).to include(">Connected<")
    expect(response.body).to include("111222333")
    expect(response.body).to include("444555666")
    expect(response.body).to include("+1 555 0100")
    expect(response.body).to include("Northwind Grocery")
    expect(response.body).to include("Subscribed since")
    expect(response.body).to include("Disconnect")
    expect(response.body).not_to include("Connect with Meta")
    expect(response.body).not_to include('data-controller="embedded-signup"')
    expect(response.body).not_to include("System user token")
    expect(response.body).not_to include("Verify token")
  end

  it "says so when a connected desk has no webhook subscription" do
    account.update!(demo_mode: false, waba_id: "111", phone_number_id: "222", access_token: "tok", connected_at: Time.current)

    get settings_path

    expect(response.body).to include("Not subscribed")
  end

  it "shows a demo desk as not connected, with Connect and no account details" do
    get settings_path

    expect(response.body).to include('data-connection-state="not_connected"')
    expect(response.body).to include(">Not connected<")
    expect(response.body).to include("Connect with Meta")
    expect(response.body).to include('data-embedded-signup-config-id-value="987654321"')
    expect(response.body).to include(%(data-embedded-signup-version-value="#{Meta::Client::GRAPH_VERSION}"))
    expect(response.body).to include('data-embedded-signup-target="status"')
    expect(response.body).not_to include("Webhook subscription")
  end

  it "shows the connected state after a successful Embedded Signup round trip" do
    stub_meta = ->(account:, **) do
      account.update!(
        demo_mode: false, waba_id: "111", phone_number_id: "222", access_token: "tok",
        connected_at: Time.current, subscribed_at: Time.current
      )
      true
    end
    allow(Meta::EmbeddedSignup).to receive(:connect, &stub_meta)

    post "/settings/embedded_signup", params: { code: "good_CODE-1", waba_id: "111", phone_number_id: "222" }
    follow_redirect!

    expect(response.body).to include("WhatsApp connected.")
    expect(response.body).to include('data-connection-state="connected"')
    expect(response.body).not_to include("Connect with Meta")
  end

  it "keeps showing Connect and Meta's reason when the code exchange fails" do
    allow(Meta::EmbeddedSignup).to receive(:connect) do |account:, **|
      account.errors.add(:base, "Meta did not accept the signup code: This authorization code has been used")
      false
    end

    post "/settings/embedded_signup", params: { code: "good_CODE-1", waba_id: "111", phone_number_id: "222" }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("This authorization code has been used")
    expect(response.body).to include('data-connection-state="not_connected"')
    expect(response.body).to include("Connect with Meta")
  end

  it "sends a reload of the signup URL back to the connection page" do
    get "/settings/embedded_signup"

    expect(response).to redirect_to("/settings")
  end

  it "offers the signup script again only to reconnect a live desk" do
    account.update!(demo_mode: false, waba_id: "111", phone_number_id: "222", access_token: "tok", reconnect_required: true)

    get settings_path

    expect(response.body).to include("Reconnect")
    expect(response.body).to include('data-embedded-signup-app-id-value="1234567890"')
    expect(response.body).to include("Disconnect")
  end

  it "allows the Facebook SDK and signup frames in the content security policy" do
    get settings_path

    policy = response.headers["Content-Security-Policy"]
    expect(policy).to include("https://connect.facebook.net")
    expect(policy).to include("https://www.facebook.com")
    expect(policy).to include("https://web.facebook.com")
    expect(policy).to include("https://fonts.googleapis.com")
    expect(policy).to include("https://fonts.gstatic.com")

    nonce = policy[/script-src[^;]*'nonce-([^']+)'/, 1]
    expect(nonce).to be_present
    expect(response.body).to include(%(nonce="#{nonce}"))
  end

  it "explains that Embedded Signup is not configured, for a demo desk too" do
    ENV["META_APP_ID"] = ""

    get settings_path

    expect(response.body).to include("Embedded Signup is not configured")
    expect(response.body).to include("System user token")
    expect(response.body).not_to include("Connect with Meta")
  end

  it "explains that Embedded Signup is not configured on a live desk" do
    ENV["META_APP_ID"] = ""
    account.update!(demo_mode: false, waba_id: "111", phone_number_id: "222", access_token: "tok")

    get settings_path

    expect(response.body).to include("Embedded Signup is not configured")
    expect(response.body).not_to include("System user token")
    expect(response.body).not_to include("Connect with Meta")
  end

  it "removes the per-desk verify token action" do
    post "/settings/regenerate_verify_token"

    expect(response).to have_http_status(:not_found)
  end

  it "offers a reconnect when Meta has rejected the token" do
    account.update!(
      demo_mode: false,
      waba_id: "111",
      phone_number_id: "222",
      access_token: "tok",
      reconnect_required: true
    )

    get settings_path

    expect(response.body).to include("Reconnect")
  end

  it "documents Embedded Signup instead of a pasted verify token" do
    readme = Rails.root.join("README.md").read

    expect(readme).to include("Embedded Signup")
    expect(readme).to include("META_EMBEDDED_SIGNUP_CONFIG_ID")
    expect(readme).not_to include("paste the verify token")
    expect(readme).not_to include("save the WABA id, phone number id, and token")
  end

  it "starts Embedded Signup from the connection page script" do
    source = Rails.root.join("app/javascript/controllers/embedded_signup_controller.js").read

    expect(source).to include("FB.login")
    expect(source).to include("config_id")
    expect(source).to include("response_type")
    expect(source).to include("sessionInfoVersion")
    expect(source).to include("WA_EMBEDDED_SIGNUP")
    expect(source).to match(/origin\.endsWith\(\s*["']facebook\.com["']\s*\)/)
    expect(source).to match(/===?\s*["']FINISH["']/)
    expect(source).to include("CANCEL")
    expect(source).not_to match(/CANCEL["'][\s\S]{0,160}embedded_signup/)
    finish = source[/FINISH["'][\s\S]{0,700}/]
    expect(finish).to include("waba_id")
    expect(finish).to include("phone_number_id")
    expect(source).to include("/settings/embedded_signup")
  end
end
