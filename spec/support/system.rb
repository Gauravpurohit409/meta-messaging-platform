require "capybara/rspec"
require "capybara/cuprite"

Capybara.register_driver(:cuprite) do |app|
  options = { "no-sandbox" => nil, "disable-gpu" => nil, "disable-dev-shm-usage" => nil }
  browser_path = ENV["BROWSER_PATH"].presence || %w[/usr/local/bin/google-chrome /usr/bin/google-chrome /usr/bin/chromium].find { |path| File.exist?(path) }
  Capybara::Cuprite::Driver.new(
    app,
    window_size: [ 1280, 1000 ],
    browser_path: browser_path,
    browser_options: options,
    process_timeout: 20,
    headless: true
  )
end

Capybara.javascript_driver = :cuprite
Capybara.default_max_wait_time = 5

RSpec.configure do |config|
  config.include Warden::Test::Helpers, type: :system

  config.before(:suite) { Warden.test_mode! }
  config.before(:each, type: :system) { driven_by :cuprite }
  config.after(:each, type: :system) { Warden.test_reset! }
end

# Serves a tiny PNG for any image requested from the fake CDN, so previews of
# pasted links can be checked without leaving the machine.
module RemoteImageStub
  def stub_remote_images(host: "cdn.example.com")
    browser = page.driver.browser
    browser.network.intercept
    browser.on(:request) do |request|
      if URI.parse(request.url).host == host
        request.respond(body: MediaFiles::CONTENT[:png], headers: { "Content-Type" => "image/png" })
      else
        request.continue
      end
    end
  end
end

RSpec.configure { |config| config.include RemoteImageStub, type: :system }
