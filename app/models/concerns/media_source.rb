# Header media that arrives as an Active Storage upload or as a public link.
# The including model supplies the format (IMAGE, VIDEO, DOCUMENT or nil) and
# whether the media is required.
module MediaSource
  extend ActiveSupport::Concern

  class_methods do
    def media_source(attachment, url:, format:, required:)
      has_one_attached attachment

      before_validation { prefer_one_media_source(attachment, url) }
      validate { check_media_source(attachment, url, instance_exec(&format), instance_exec(&required)) }
      after_save_commit { discard_replaced_media(attachment) }

      define_method("#{attachment}_link") { media_link_for(attachment, url) }
      define_method("#{attachment}_filename") { media_filename_for(attachment, url) }
      define_method("#{attachment}_present?") { public_send(attachment).attached? || public_send(url).present? }
    end
  end

  private

  def prefer_one_media_source(attachment, url)
    @replaced_media = Array(@replaced_media) - [ attachment ]
    self[url] = public_send(url).to_s.strip.presence
    return if self[url].blank?

    if attachment_changes[attachment.to_s]
      self[url] = nil
    elsif public_send(attachment).attached?
      @replaced_media = [ *@replaced_media, attachment ]
    end
  end

  def check_media_source(attachment, url, format, required)
    return unless MediaRules.media_format?(format)

    if self[url].present?
      MediaRules.url_errors(format, self[url]).each { |message| errors.add(url, message) }
    elsif public_send(attachment).attached?
      MediaRules.blob_errors(format, public_send(attachment).blob).each { |message| errors.add(attachment, message) }
    elsif required
      errors.add(attachment, "is required: upload a file or paste a public link")
    end
  end

  def discard_replaced_media(attachment)
    return unless Array(@replaced_media).delete(attachment)

    public_send(attachment).purge_later
  end

  def media_link_for(attachment, url)
    return self[url] if self[url].present?
    return unless public_send(attachment).attached?

    PublicMediaUrl.call(public_send(attachment))
  end

  def media_filename_for(attachment, url)
    return public_send(attachment).filename.to_s if public_send(attachment).attached?

    File.basename(URI.parse(self[url].to_s).path.to_s).presence
  rescue URI::InvalidURIError
    nil
  end
end
