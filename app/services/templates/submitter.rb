module Templates
  class Submitter
    def self.call(template)
      new(template).call
    end

    def initialize(template)
      @template = template
    end

    def call
      unless @template.editable?
        @template.errors.add(:base, "Only drafts and rejected templates can be submitted")
        return false
      end
      return false unless @template.valid?(:submit)

      account = @template.user.whatsapp_account
      if account && !account.demo_mode? && !account.live?
        return fail_with("This WhatsApp account is restricted or has lost its credentials, so templates cannot be submitted. Check the notice under Connection.")
      end

      client = Meta::Client.new(account)
      record_submission(client.submit_template(@template))
      schedule_demo_review if client.demo? && @template.pending?
      true
    rescue Meta::Client::Error => error
      fail_with(meta_failure(error, account))
    rescue StandardError => error
      Rails.logger.error("Template #{@template.id} submit failed: #{error.class}: #{error.message}")
      fail_with("Something went wrong while submitting (#{error.class}). Try again, and if it keeps happening check the service logs.")
    end

    private

    def record_submission(result)
      status = result["status"].to_s.downcase
      status = "pending" unless Template::STATUSES.include?(status)

      attributes = {
        meta_template_id: result["id"].presence || @template.meta_template_id,
        status: status,
        submitted_at: Time.current,
        rejection_reason: nil,
        submission_error: nil
      }
      attributes[:approved_at] = Time.current if status == "approved"
      category = result["category"].to_s
      attributes[:category] = category if TemplateTypeRules.allowed?(category, @template.template_type)
      @template.update!(attributes)
    end

    # Meta can take a few seconds to answer and the review job needs the worker, so a
    # broken queue must not leave a demo template stuck in pending.
    def schedule_demo_review
      SimulateTemplateReviewJob.set(wait: 3.seconds).perform_later(@template.id)
    rescue StandardError => error
      Rails.logger.error("Demo review could not be queued (#{error.class}: #{error.message}); reviewing now")
      SimulateTemplateReviewJob.perform_now(@template.id)
    end

    def meta_failure(error, account)
      return error.display_message unless error.token_problem?

      account&.update(reconnect_required: true)
      "#{error.display_message}. Meta rejected the saved access token. Reconnect under Connection, then submit again."
    end

    def fail_with(message)
      @template.errors.add(:base, message)
      @template.update_column(:submission_error, message) if @template.persisted?
      false
    end
  end
end
