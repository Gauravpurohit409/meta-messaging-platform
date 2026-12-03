RSpec.configure do |config|
  config.after(:suite) do
    FileUtils.rm_rf(Rails.root.join("tmp/spec_media"))
    FileUtils.rm_rf(Dir[Rails.root.join("tmp/storage/*")])
  end
end
