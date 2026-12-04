module Campaigns
  class Launcher
    def self.call(campaign, scheduled_at: nil)
      new(campaign, scheduled_at: scheduled_at).call
    end

    def initialize(campaign, scheduled_at:)
      @campaign = campaign
      @scheduled_at = scheduled_at
    end

    def call
      launched = false
      enqueue = nil
      @campaign.with_lock do
        unless @campaign.draft?
          @campaign.errors.add(:base, "This campaign has already been launched")
          next
        end
        unless @campaign.template.approved?
          @campaign.errors.add(:base, "The template has to be approved before you can send it")
          next
        end
        if @campaign.variant_template && !@campaign.variant_template.approved?
          @campaign.errors.add(:base, "Version B has to be approved before you can send it")
          next
        end
        unless @campaign.valid?
          next
        end
        if @campaign.recipients.none?
          @campaign.errors.add(:base, "Add at least one recipient")
          next
        end

        if @campaign.template.category == "MARKETING"
          missing_consent = missing_consent_numbers
          if missing_consent.any?
            @campaign.errors.add(:base, "#{missing_consent.size} recipients have no opt-in record: #{missing_consent.first(3).join(', ')}")
            next
          end
        end

        missing = missing_parameters
        if missing.any?
          missing.first(5).each { |message| @campaign.errors.add(:base, message) }
          next
        end

        @campaign.assign_variants!

        if @scheduled_at.present? && @scheduled_at.future?
          @campaign.update!(status: "scheduled", scheduled_at: @scheduled_at, failure_reason: nil)
          enqueue = -> { CampaignSenderJob.set(wait_until: @scheduled_at).perform_later(@campaign.id) }
        else
          @campaign.update!(status: "running", started_at: Time.current, scheduled_at: nil, failure_reason: nil)
          enqueue = -> { CampaignSenderJob.perform_later(@campaign.id) }
        end
        launched = true
      end
      # The worker skips a campaign it finds in draft, so the job must not be
      # queued until the status change above has been committed.
      enqueue&.call
      launched
    end

    private

    def missing_consent_numbers
      numbers = @campaign.recipients.pluck(:phone_number)
      consented = Consent.where(user_id: @campaign.user_id, phone_number: numbers).pluck(:phone_number)
      numbers - consented
    end

    def missing_parameters
      keys = @campaign.template.required_parameter_keys
      @campaign.recipients.flat_map do |recipient|
        merged = @campaign.parameters_for(recipient)
        keys.filter_map do |key|
          next if merged[key].present?

          "#{recipient.phone_number} is missing #{@campaign.template.parameter_label(key)}"
        end
      end
    end
  end
end
