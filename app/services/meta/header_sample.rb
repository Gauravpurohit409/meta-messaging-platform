require "ipaddr"
require "resolv"

module Meta
  # Loads the sample header media for a template so it can be handed to Meta's
  # resumable upload API. Uploads come from Active Storage; links are fetched
  # over https, refusing private addresses, redirects, and oversized files.
  class HeaderSample
    Sample = Struct.new(:data, :content_type, :filename, keyword_init: true)

    def self.call(template)
      new(template).call
    end

    def initialize(template)
      @template = template
    end

    def call
      if @template.sample_media.attached?
        blob = @template.sample_media.blob
        Sample.new(data: blob.download, content_type: blob.content_type, filename: blob.filename.to_s)
      elsif @template.sample_media_url.present?
        fetch(@template.sample_media_url)
      else
        raise Client::Error, "Add a sample #{@template.header_format.downcase} before submitting"
      end
    end

    private

    def fetch(link)
      uri = URI.parse(link)
      rule = MediaRules.rule(@template.header_format)
      ensure_public_host!(uri.host)

      body = +""
      response = Faraday.new(url: link) do |builder|
        builder.options.timeout = 20
        builder.options.open_timeout = 8
      end.get do |request|
        request.options.on_data = proc do |chunk, received|
          raise Client::Error, "The sample link is larger than #{MediaRules.max_size_label(@template.header_format)}" if received > rule[:max_bytes]

          body << chunk
        end
      end
      raise Client::Error, "The sample link returned #{response.status}" unless response.success?

      content_type = response.headers["content-type"].to_s.split(";").first.to_s.strip.downcase
      unless rule[:content_types].include?(content_type)
        raise Client::Error, "The sample link must serve #{rule[:accepts]}, not #{content_type.presence || "an unknown type"}"
      end

      Sample.new(data: body, content_type: content_type, filename: File.basename(uri.path).presence || "sample")
    rescue Faraday::Error, URI::InvalidURIError => error
      raise Client::Error, "Could not download the sample link (#{error.message})"
    end

    def ensure_public_host!(host)
      addresses = Resolv.getaddresses(host.to_s)
      raise Client::Error, "The sample link host could not be found" if addresses.empty?

      private_address = addresses.any? do |address|
        ip = IPAddr.new(address)
        ip.private? || ip.loopback? || ip.link_local?
      end
      raise Client::Error, "The sample link has to be on a public host" if private_address
    end
  end
end
