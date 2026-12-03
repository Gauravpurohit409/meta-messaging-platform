# The address Meta fetches uploaded media from. It goes through the app's
# storage proxy so the link never expires and works with any storage service.
class PublicMediaUrl
  class MissingHost < StandardError; end

  def self.call(attachment)
    options = Rails.application.routes.default_url_options.dup
    raise MissingHost, "Set APP_HOST so Meta can fetch uploaded media" if options[:host].blank?

    Rails.application.routes.url_helpers.rails_storage_proxy_url(attachment.blob, **options)
  end
end
