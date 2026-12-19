class RenameActiveStorageServiceAmazonToS3 < ActiveRecord::Migration[7.0]
  def up
    ActiveStorage::Blob
      .unscoped
      .where(service_name: "amazon")
      .in_batches
      .update_all(service_name: "s3")
  end

  def down
    ActiveStorage::Blob
      .unscoped
      .where(service_name: "s3")
      .in_batches
      .update_all(service_name: "amazon")
  end
end
