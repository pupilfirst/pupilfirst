require "rails_helper"
require Rails.root.join(
          "db/migrate/20241219120000_rename_active_storage_service_amazon_to_s3"
        )

describe RenameActiveStorageServiceAmazonToS3 do
  let(:migration) { described_class.new }

  def create_blob(service_name:)
    ActiveStorage::Blob.create!(
      key: SecureRandom.base58(28),
      filename: "example.txt",
      content_type: "text/plain",
      byte_size: 12,
      checksum: Digest::MD5.base64digest("hello world!"),
      service_name: service_name
    )
  end

  it "renames amazon service blobs to s3 on up and reverses on down" do
    amazon_blob = create_blob(service_name: "amazon")
    local_blob = create_blob(service_name: "local")
    already_s3_blob = create_blob(service_name: "s3")

    migration.up

    expect(amazon_blob.reload.service_name).to eq("s3")
    expect(local_blob.reload.service_name).to eq("local")
    expect(already_s3_blob.reload.service_name).to eq("s3")

    migration.down

    expect(amazon_blob.reload.service_name).to eq("amazon")
    expect(local_blob.reload.service_name).to eq("local")
    expect(already_s3_blob.reload.service_name).to eq("amazon")
  end
end
