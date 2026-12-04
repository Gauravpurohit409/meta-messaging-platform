require "faraday"

# Points Meta::Client at a Faraday test adapter so live calls never leave the machine.
module GraphStub
  def stub_graph_client
    stubs = Faraday::Adapter::Test::Stubs.new
    yield stubs
    connection = Faraday.new(url: "https://graph.facebook.com/test") do |builder|
      builder.request :json
      builder.response :json, content_type: /\bjson$/
      builder.adapter :test, stubs
    end
    allow_any_instance_of(Meta::Client).to receive(:connection).and_return(connection)
    stubs
  end

  def graph_json
    { "Content-Type" => "application/json" }
  end

  def graph_error(message, code, subcode: nil, title: nil, details: nil, trace: "AbCdEf123")
    error = { "message" => message, "type" => "OAuthException", "code" => code, "fbtrace_id" => trace }
    error["error_subcode"] = subcode if subcode
    error["error_user_title"] = title if title
    error["error_user_msg"] = message if title
    error["error_data"] = { "details" => details } if details
    { "error" => error }.to_json
  end
end

RSpec.configure { |config| config.include GraphStub }
