require "rails_helper"
require "yaml"

RSpec.describe "Render blueprint" do
  let(:blueprint) { YAML.safe_load_file(Rails.root.join("render.yaml")) }

  it "uses no free plans" do
    plans = [ blueprint.fetch("databases"), blueprint.fetch("services") ].flatten.map { |entry| entry["plan"] }
    expect(plans).not_to include("free")
  end

  it "purges retained data every day" do
    cron = blueprint.fetch("services").find { |entry| entry["type"] == "cron" && entry["name"] == "meta-messaging-retention" }
    expect(cron["startCommand"]).to eq("bundle exec rails retention:purge")
  end

  describe "the Sidekiq worker" do
    let(:services) { blueprint.fetch("services") }
    let(:web) { services.find { |entry| entry["name"] == "meta-messaging-platform" } }
    let(:worker) { services.find { |entry| entry["type"] == "worker" } }

    def env_var(service, key)
      service.fetch("envVars").find { |entry| entry["key"] == key }
    end

    it "runs Sidekiq with the checked-in queue config" do
      expect(worker["startCommand"]).to eq("bundle exec sidekiq -C config/sidekiq.yml")
    end

    it "shares Redis and Postgres with the web service, so jobs the web service queues reach it" do
      %w[REDIS_URL REDIS_URL_CABLE DATABASE_URL].each do |key|
        expect(env_var(worker, key)).to eq(env_var(web, key)), "#{key} differs between web and worker"
      end
    end

    it "shares the secrets that decrypt tokens and sign cookies" do
      %w[SECRET_KEY_BASE ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT].each do |key|
        expect(env_var(worker, key).dig("fromService", "name")).to eq("meta-messaging-platform")
      end
    end

    it "never drops queued jobs when Redis is full" do
      redis = services.find { |entry| entry["type"] == "keyvalue" }
      expect(redis["maxmemoryPolicy"]).to eq("noeviction")
    end
  end
end
