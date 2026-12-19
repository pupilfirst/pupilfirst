require "rails_helper"
require Rails.root.join("lib/active_storage_service_configuration")

describe ActiveStorageServiceConfiguration do
  it "defaults to :s3 when ACTIVE_STORAGE_SERVICE is unset" do
    expect(described_class.resolve({})).to eq(:s3)
  end

  it "defaults to :s3 when ACTIVE_STORAGE_SERVICE is blank" do
    expect(described_class.resolve("ACTIVE_STORAGE_SERVICE" => "")).to eq(:s3)
    expect(described_class.resolve("ACTIVE_STORAGE_SERVICE" => "   ")).to eq(
      :s3
    )
  end

  it "uses :s3 when ACTIVE_STORAGE_SERVICE is s3" do
    expect(described_class.resolve("ACTIVE_STORAGE_SERVICE" => "s3")).to eq(:s3)
  end

  it "preserves local and other service names" do
    expect(described_class.resolve("ACTIVE_STORAGE_SERVICE" => "local")).to eq(
      :local
    )
    expect(described_class.resolve("ACTIVE_STORAGE_SERVICE" => "test")).to eq(
      :test
    )
  end

  it "maps explicit amazon to :s3 and emits a deprecation warning" do
    result = nil

    expect {
      result = described_class.resolve("ACTIVE_STORAGE_SERVICE" => "amazon")
    }.to output(
      a_string_including(
        "ACTIVE_STORAGE_SERVICE=amazon is deprecated; use ACTIVE_STORAGE_SERVICE=s3 instead"
      )
    ).to_stderr

    expect(result).to eq(:s3)
  end
end
