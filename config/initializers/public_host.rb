# Host used for links that leave the app, such as uploaded media that Meta downloads.
# The Sidekiq worker has no request, so it reads APP_HOST (or Render's own hostname on the web service).
Rails.application.routes.default_url_options =
  if Rails.env.production?
    { host: ENV["APP_HOST"].presence || ENV["RENDER_EXTERNAL_HOSTNAME"].presence, protocol: "https" }
  elsif Rails.env.development?
    { host: "localhost", port: 47291 }
  else
    { host: "example.com" }
  end
