require "rails_helper"

# Rails 8.0 enqueues Sidekiq jobs immediately, even inside a transaction. A worker
# that picks the job up before the launch commits sees a draft campaign, skips it,
# and the send stalls at zero delivered.
RSpec.describe Campaigns::Launcher, "enqueueing" do
  def draft_campaign
    user = create(:user)
    template = create(:template, user: user, status: "approved")
    campaign = user.campaigns.create!(
      template: template,
      name: "Pickup",
      default_parameters: { "body_1" => "Asha", "body_2" => "NW-1" }
    )
    campaign.recipients.create!(phone_number: "919830001111")
    campaign
  end

  def open_transactions_when_enqueued
    baseline = ActiveRecord::Base.connection.open_transactions
    depths = []
    subscriber = ActiveSupport::Notifications.subscribe(/\Aenqueue(_at)?\.active_job\z/) do
      depths << ActiveRecord::Base.connection.open_transactions - baseline
    end
    yield
    depths
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  it "enqueues an immediate send only after the campaign is committed as running" do
    campaign = draft_campaign

    depths = open_transactions_when_enqueued { described_class.call(campaign) }

    expect(depths).to eq([ 0 ])
    expect(campaign.reload.status).to eq("running")
  end

  it "enqueues a scheduled send only after the campaign is committed as scheduled" do
    campaign = draft_campaign

    depths = open_transactions_when_enqueued { described_class.call(campaign, scheduled_at: 1.hour.from_now) }

    expect(depths).to eq([ 0 ])
    expect(campaign.reload.status).to eq("scheduled")
  end

  it "enqueues nothing when the launch is refused" do
    campaign = draft_campaign
    campaign.template.update!(status: "pending")

    depths = open_transactions_when_enqueued { described_class.call(campaign) }

    expect(depths).to be_empty
  end
end
