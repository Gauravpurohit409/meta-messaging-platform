require "faraday"

module Meta
  class Client
    class Error < StandardError
      attr_reader :code, :subcode, :fbtrace_id, :body

      def initialize(message, code: nil, subcode: nil, fbtrace_id: nil, body: nil)
        super(message)
        @code = code
        @subcode = subcode
        @fbtrace_id = fbtrace_id
        @body = body
      end

      # Builds the error from a Graph API error body, keeping the parts Meta
      # puts the real reason in (user title, user message, error_data details).
      def self.from_graph(data, fallback: "Meta rejected the request")
        error = data.is_a?(Hash) && data["error"].is_a?(Hash) ? data["error"] : {}
        message = error["error_user_msg"].presence || error["message"].presence || fallback
        title = error["error_user_title"].presence
        message = "#{title}. #{message}" if title && !message.start_with?(title)
        details = error.dig("error_data", "details").presence if error["error_data"].is_a?(Hash)
        message = "#{message} (#{details})" if details.is_a?(String) && !message.include?(details)
        new(message, code: error["code"], subcode: error["error_subcode"], fbtrace_id: error["fbtrace_id"], body: data)
      end

      # What to show a person: the reason plus the ids Meta support asks for.
      def display_message
        reference = [ ("code #{code}" if code.present?), ("subcode #{subcode}" if subcode.present?), ("trace #{fbtrace_id}" if fbtrace_id.present?) ].compact
        reference.any? ? "#{message} (Meta #{reference.join(", ")})" : message
      end

      def token_problem?
        code.to_s == "190"
      end
    end

    class RateLimitError < Error; end

    GRAPH_VERSION = ENV.fetch("META_GRAPH_VERSION", "v26.0")
    RATE_LIMIT_CODES = %w[130429 80007 131048 131056].freeze

    def initialize(account)
      @account = account
    end

    def demo?
      @account.nil? || @account.demo_mode? || !@account.live?
    end

    def submit_template(template)
      if demo?
        return {
          "id" => template.meta_template_id.presence || "demo_#{SecureRandom.hex(6)}",
          "status" => "PENDING",
          "category" => template.category
        }
      end

      payload = TemplatePayload.build(template, header_handle: (upload_header_sample(template) if template.media_type?))
      if template.meta_template_id.present?
        post(template.meta_template_id, payload)
      else
        post("#{@account.waba_id}/message_templates", payload)
      end
    end

    def send_template_message(to:, template:, parameters:, media: nil)
      if demo?
        return { "messages" => [ { "id" => "wamid.demo.#{SecureRandom.hex(12)}" } ] }
      end

      post(
        "#{@account.phone_number_id}/messages",
        MessagePayload.build(template: template, to: to, parameters: parameters, media: media)
      )
    end

    def delete_template(template)
      return true if demo?

      response = connection.delete("#{@account.waba_id}/message_templates") do |request|
        request.params["name"] = template.name
      end
      interpret(response)
      true
    end

    private

    # Meta's resumable upload API turns the sample file into the handle a media header example needs.
    def upload_header_sample(template)
      app_id = AppConfig.app_id
      raise Error, "Set META_APP_ID so sample media can be uploaded to Meta" if app_id.blank?

      sample = HeaderSample.call(template)
      session = post("#{app_id}/uploads", {}, params: {
        file_name: sample.filename,
        file_length: sample.data.bytesize,
        file_type: sample.content_type
      })
      response = upload_connection.post(session["id"], sample.data) do |request|
        request.headers["Authorization"] = "OAuth #{@account.access_token}"
        request.headers["file_offset"] = "0"
        request.headers["Content-Type"] = "application/octet-stream"
      end
      handle = interpret(response)["h"]
      raise Error, "Meta did not return a handle for the sample media" if handle.blank?

      handle
    rescue Faraday::Error => error
      raise Error.new("Could not reach Meta (#{error.message})")
    end

    def upload_connection
      @upload_connection ||= Faraday.new(url: "https://graph.facebook.com/#{GRAPH_VERSION}") do |builder|
        builder.response :json, content_type: /\bjson$/
        builder.options.timeout = 60
        builder.options.open_timeout = 8
        builder.adapter Faraday.default_adapter
      end
    end

    def post(path, body, params: nil)
      interpret(connection.post(path, body) { |request| request.params.update(params) if params })
    rescue Faraday::Error => error
      raise Error.new("Could not reach Meta (#{error.message})")
    end

    def interpret(response)
      data = response.body
      unreadable = false
      if data.is_a?(String) && data.present?
        begin
          data = JSON.parse(data)
        rescue JSON::ParserError
          unreadable = true
        end
      end
      data = {} unless data.is_a?(Hash)
      raise Error.new("Meta returned a response Marquee could not read (HTTP #{response.status})") if unreadable && response.success?
      return data if response.success?

      failure = Error.from_graph(data, fallback: "Meta rejected the request (HTTP #{response.status})")
      if RATE_LIMIT_CODES.include?(failure.code.to_s)
        raise RateLimitError.new(failure.message, code: failure.code, subcode: failure.subcode, fbtrace_id: failure.fbtrace_id, body: data)
      end

      raise failure
    end

    def connection
      @connection ||= Faraday.new(url: "https://graph.facebook.com/#{GRAPH_VERSION}") do |builder|
        builder.request :json
        builder.response :json, content_type: /\bjson$/
        builder.headers["Authorization"] = "Bearer #{@account.access_token}"
        builder.options.timeout = 20
        builder.options.open_timeout = 8
        builder.adapter Faraday.default_adapter
      end
    end
  end
end
