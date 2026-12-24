require "rails_helper"

describe "File storage configuration" do
  # Builds the S3 service from config/storage.yml, the same way Rails does at boot.
  def build_service(env = {})
    stub_const(
      "ENV",
      ENV.to_h.except("AWS_ENDPOINT", "AWS_FORCE_PATH_STYLE").merge(env)
    )

    configurations =
      ActiveSupport::ConfigurationFile.parse(
        Rails.root.join("config/storage.yml")
      ).deep_symbolize_keys

    ActiveStorage::Service.configure(:s3, configurations)
  end

  it "keeps the legacy amazon service name as an identical alias of s3" do
    stub_const("ENV", ENV.to_h.except("AWS_ENDPOINT", "AWS_FORCE_PATH_STYLE"))

    configurations =
      ActiveSupport::ConfigurationFile.parse(
        Rails.root.join("config/storage.yml")
      ).deep_symbolize_keys

    expect(configurations[:amazon]).to eq(configurations[:s3])
    expect(configurations[:s3][:service]).to eq("S3")
  end


  def download_url(service)
    service.url(
      "file-key",
      expires_in: 5.minutes,
      filename: ActiveStorage::Filename.new("report.pdf"),
      disposition: :attachment,
      content_type: "application/pdf"
    )
  end

  it "uses AWS S3 when no endpoint is configured" do
    service = build_service
    client_config = service.client.client.config

    expect(service).to be_a(ActiveStorage::Service::S3Service)
    expect(service.bucket.name).to eq(Settings.aws.bucket)
    expect(client_config.region).to eq(Settings.aws.region)
    expect(client_config.endpoint.host).to end_with("amazonaws.com")
    expect(client_config.force_path_style).to eq(false)
  end

  it "sends requests to an S3-compatible server when an endpoint is configured" do
    service = build_service("AWS_ENDPOINT" => "https://storage.example.org")
    client_config = service.client.client.config

    expect(client_config.endpoint.to_s).to eq("https://storage.example.org")
    expect(client_config.force_path_style).to eq(true)
    expect(service.bucket.name).to eq(Settings.aws.bucket)
    expect(download_url(service)).to start_with(
      "https://storage.example.org/#{Settings.aws.bucket}/file-key?"
    )
  end

  it "allows the addressing style of an S3-compatible server to be changed" do
    service =
      build_service(
        "AWS_ENDPOINT" => "https://storage.example.org",
        "AWS_FORCE_PATH_STYLE" => "false"
      )

    expect(service.client.client.config.force_path_style).to eq(false)
    expect(download_url(service)).to start_with(
      "https://#{Settings.aws.bucket}.storage.example.org/file-key?"
    )
  end
end
