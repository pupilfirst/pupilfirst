require "rails_helper"

RSpec.describe "Client-side Rollbar", type: :request do
  let!(:school) { create :school, :current }

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("ROLLBAR_CLIENT_TOKEN").and_return(token)
  end

  context "without a client token" do
    let(:token) { nil }

    it "omits the Rollbar script and provides local logging" do
      get root_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("window.Rollbar =")
      expect(Nokogiri::HTML(response.body).css("script[src]").pluck("src")).not_to include(a_string_matching(%r{/rollbar[.-]}))
    end
  end

  context "with a client token" do
    let(:token) { "test-client-token" }

    it "loads the Rollbar entrypoint" do
      get root_path

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("window.Rollbar =")
      expect(Nokogiri::HTML(response.body).css("script[src]").pluck("src")).to include(a_string_matching(%r{/rollbar[.-]}))
    end
  end
end
