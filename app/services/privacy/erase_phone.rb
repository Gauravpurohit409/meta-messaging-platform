module Privacy
  module ErasePhone
    module_function

    # Removes a person's number from this desk. An existing opt-out is kept
    # only as a hash so later marketing from the same desk still does not send.
    def call(user:, phone_number:)
      number = PhoneNumbers.normalize(phone_number)
      consent = Consent.find_by(user: user, phone_number: number)
      MarketingSuppression.record!(user: user, phone_number: number) if consent&.revoked_at.present?
      consent&.destroy!

      CampaignRecipient.joins(:campaign).where(campaigns: { user_id: user.id }, phone_number: number).delete_all

      account = user.whatsapp_account
      InboundMessage.where(whatsapp_account_id: account.id, from_number: number).delete_all if account
    end
  end
end
