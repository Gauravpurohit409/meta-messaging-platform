# Header media limits per WhatsApp Cloud API media type. Meta rejects anything
# outside these, so the desk checks them before a template or campaign is saved.
module MediaRules
  FORMATS = %w[IMAGE VIDEO DOCUMENT].freeze

  RULES = {
    "IMAGE" => {
      label: "Image",
      accepts: "PNG or JPEG",
      content_types: %w[image/png image/jpeg],
      extensions: %w[png jpg jpeg],
      max_bytes: 5.megabytes
    },
    "VIDEO" => {
      label: "Video",
      accepts: "MP4 or 3GP",
      content_types: %w[video/mp4 video/3gpp],
      extensions: %w[mp4 3gp],
      max_bytes: 16.megabytes
    },
    "DOCUMENT" => {
      label: "Document",
      accepts: "PDF",
      content_types: %w[application/pdf],
      extensions: %w[pdf],
      max_bytes: 100.megabytes
    }
  }.freeze

  module_function

  def rule(format)
    RULES.fetch(format.to_s)
  end

  def media_format?(format)
    FORMATS.include?(format.to_s)
  end

  def max_size_label(format)
    "#{rule(format)[:max_bytes] / 1.megabyte}MB"
  end

  def accept_attribute(format)
    rule = rule(format)
    (rule[:content_types] + rule[:extensions].map { |extension| ".#{extension}" }).join(",")
  end

  def client_rules
    RULES.transform_values do |rule|
      rule.slice(:label, :accepts, :content_types, :extensions, :max_bytes)
    end
  end

  # Returns a list of problems with an uploaded blob. An empty list means it is fine.
  def blob_errors(format, blob)
    rule = rule(format)
    errors = []
    unless rule[:content_types].include?(blob.content_type.to_s)
      errors << "must be #{rule[:accepts]} for #{rule[:label].downcase} templates"
    end
    errors << "must be #{max_size_label(format)} or smaller" if blob.byte_size.to_i > rule[:max_bytes]
    errors
  end

  # Links cannot be size-checked without fetching them, so only the address and
  # the file extension are validated. Meta checks the file itself at send time.
  def url_errors(format, value)
    rule = rule(format)
    uri = URI.parse(value.to_s.strip)
    return [ "must be a public https link" ] unless uri.is_a?(URI::HTTPS) && uri.host.present?

    extension = File.extname(uri.path.to_s).delete_prefix(".").downcase
    return [] if rule[:extensions].include?(extension)

    [ "must point to a #{rule[:accepts]} file (ending in .#{rule[:extensions].first})" ]
  rescue URI::InvalidURIError
    [ "is not a valid link" ]
  end
end
