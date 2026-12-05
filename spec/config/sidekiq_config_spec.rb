require "rails_helper"
require "erb"
require "yaml"

RSpec.describe "Sidekiq worker configuration" do
  def load_yaml(path, **options)
    YAML.safe_load(ERB.new(Rails.root.join(path).read).result, permitted_classes: [ Symbol ], **options)
  end

  let(:sidekiq_config) { load_yaml("config/sidekiq.yml", symbolize_names: true) }
  let(:listed_queues) { sidekiq_config.fetch(:queues).map { |queue| Array(queue).first.to_s } }

  it "works every queue the app enqueues to, including Active Storage" do
    Rails.application.eager_load!
    job_queues = ApplicationJob.descendants.map { |job| job.new.queue_name.to_s }
    storage_queues = ActiveStorage.queues.values.map(&:to_s)

    expect(listed_queues).to include(*job_queues, *storage_queues)
  end

  it "gives each Sidekiq thread its own database connection" do
    original = ENV.to_h.slice("RAILS_MAX_THREADS", "SIDEKIQ_CONCURRENCY")
    ENV["RAILS_MAX_THREADS"] = "3"
    ENV.delete("SIDEKIQ_CONCURRENCY")

    pool = load_yaml("config/database.yml", aliases: true).fetch("production").fetch("pool")

    expect(pool.to_i).to be >= load_yaml("config/sidekiq.yml", symbolize_names: true).fetch(:concurrency).to_i
  ensure
    %w[RAILS_MAX_THREADS SIDEKIQ_CONCURRENCY].each { |key| original.key?(key) ? ENV[key] = original[key] : ENV.delete(key) }
  end

  it "polls scheduled jobs often enough for a three second demo review" do
    expect(sidekiq_config.fetch(:average_scheduled_poll_interval).to_f).to be <= 1
  end
end
