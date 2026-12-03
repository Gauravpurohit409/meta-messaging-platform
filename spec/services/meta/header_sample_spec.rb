require "rails_helper"

RSpec.describe Meta::HeaderSample do
  it "reads an uploaded sample from storage" do
    template = create(:template, template_type: "IMAGE")
    template.sample_media.attach(MediaFiles.attachable(:png))

    sample = described_class.call(template)

    expect(sample.content_type).to eq("image/png")
    expect(sample.filename).to eq("sample.png")
    expect(sample.data).to eq(MediaFiles::CONTENT[:png])
  end

  it "refuses a link that resolves to a private address" do
    template = create(:template, template_type: "IMAGE", sample_media_url: "https://internal.example.com/banner.png")
    allow(Resolv).to receive(:getaddresses).with("internal.example.com").and_return([ "10.0.0.5" ])
    expect(Faraday).not_to receive(:new)

    expect { described_class.call(template) }.to raise_error(Meta::Client::Error, /public host/)
  end

  it "refuses a link that does not resolve" do
    template = create(:template, template_type: "IMAGE", sample_media_url: "https://nowhere.example.com/banner.png")
    allow(Resolv).to receive(:getaddresses).and_return([])

    expect { described_class.call(template) }.to raise_error(Meta::Client::Error, /could not be found/)
  end

  it "asks for a sample when there is none" do
    template = create(:template, template_type: "VIDEO")

    expect { described_class.call(template) }.to raise_error(Meta::Client::Error, /sample video/)
  end
end
