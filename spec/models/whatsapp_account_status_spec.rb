require "rails_helper"

RSpec.describe WhatsappAccount, "connection status" do
  let(:account) { create(:user).whatsapp_account }

  it "is not connected in demo mode, even with ids saved for rehearsal" do
    account.update!(waba_id: "111", phone_number_id: "222", access_token: "tok")

    expect(account.connected?).to be(false)
  end

  it "is connected once demo mode is off and the credentials are stored" do
    account.update!(demo_mode: false, waba_id: "111", phone_number_id: "222", access_token: "tok", subscribed_at: Time.current)

    expect(account.connected?).to be(true)
    expect(account.subscribed?).to be(true)
  end

  it "forgets the connection and the subscription on release" do
    account.update!(demo_mode: false, waba_id: "111", phone_number_id: "222", access_token: "tok", subscribed_at: Time.current, connected_at: Time.current)

    account.release_meta_connection!

    expect(account.reload.connected?).to be(false)
    expect(account.subscribed?).to be(false)
    expect(account.connected_at).to be_nil
  end
end
