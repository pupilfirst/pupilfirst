# Resolve ACTIVE_STORAGE_SERVICE for production Active Storage.
# Defaults to S3 so existing AWS and S3-compatible deployments keep working
# without new environment variables. The legacy "amazon" name is mapped to
# :s3 with a deprecation warning so no new amazon-named rows are created.
module ActiveStorageServiceConfiguration
  DEFAULT_SERVICE = "s3"
  LEGACY_AMAZON_SERVICE = "amazon"
  DEPRECATION_MESSAGE =
    "ACTIVE_STORAGE_SERVICE=amazon is deprecated; use ACTIVE_STORAGE_SERVICE=s3 instead. Mapping to :s3."

  def self.resolve(env = ENV)
    raw = env["ACTIVE_STORAGE_SERVICE"].presence || DEFAULT_SERVICE

    if raw == LEGACY_AMAZON_SERVICE
      warn(DEPRECATION_MESSAGE)
      return :s3
    end

    raw.to_sym
  end
end
