require "rails_helper"

RSpec.describe Privacy::ErasePhone do
  let(:user) { create(:user) }
  let(:number) { "919830001111" }

  def opted_out_number
    template = create(:template, user: user, status: "approved")
    campaign = user.campaigns.create!(
      template: template,
      name: "List",
      status: "completed",
      default_parameters: { "body_1" => "A", "body_2" => "B" }
    )
    campaign.recipients.create!(phone_number: number)
    Consent.revoke!(user: user, phone_number: number, reason: "stop")
    InboundMessage.create!(
      whatsapp_account: user.whatsapp_account,
      wa_message_id: "wamid.erase",
      from_number: number,
      body: "STOP",
      received_at: Time.current
    )
  end

  it "keeps a hash of an opted-out number and drops the number itself" do
    opted_out_number

    described_class.call(user: user, phone_number: "+91 98300 01111")

    suppression = MarketingSuppression.find_by!(user: user)
    expect(suppression.phone_digest).to eq(Digest::SHA256.hexdigest(number))
    expect(suppression.phone_digest).not_to include(number)
    expect(Consent.where(user: user)).to be_empty
    expect(CampaignRecipient.joins(:campaign).where(campaigns: { user_id: user.id })).to be_empty
    expect(InboundMessage.where(whatsapp_account: user.whatsapp_account)).to be_empty
    expect(MarketingSuppression.suppressed?(user: user, phone_number: number)).to be(true)
  end

  it "does not keep a hash when the number had not opted out" do
    Consent.record!(user: user, phone_number: number, source: "manual_entry", wording: "Asked to be listed")

    described_class.call(user: user, phone_number: number)

    expect(MarketingSuppression.where(user: user)).to be_empty
    expect(Consent.where(user: user)).to be_empty
  end

  it "leaves the hash in place when the person later replies START" do
    opted_out_number
    described_class.call(user: user, phone_number: number)

    Consent.restore!(user: user, phone_number: number)

    expect(MarketingSuppression.suppressed?(user: user, phone_number: number)).to be(true)
  end

  it "drops the hash when the desk account is deleted" do
    opted_out_number
    described_class.call(user: user, phone_number: number)

    user.destroy!

    expect(MarketingSuppression.count).to eq(0)
  end
end
