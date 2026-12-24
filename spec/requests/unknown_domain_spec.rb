require "rails_helper"

RSpec.describe "Unknown domains", type: :request do
  before do
    create :school
    allow(Settings).to receive(:multitenancy).and_return(true)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("UNKNOWN_HOST_REDIRECT_URL").and_return(redirect_url)
  end

  context "without a configured redirect" do
    let(:redirect_url) { nil }

    it "returns a 404 without rendering a school layout" do
      get root_path

      expect(response).to have_http_status(:not_found)
      expect(response.body).to eq("Not Found")
      expect(response.headers["Location"]).to be_nil
    end
  end

  context "with a configured redirect" do
    let(:redirect_url) { "https://lms.example.org/welcome?source=school" }

    it "redirects to the configured host and preserves the query" do
      get root_path

      expect(response).to redirect_to("https://lms.example.org/welcome?source=school&redirect_from=test.host")
    end
  end

  context "with an invalid redirect" do
    let(:redirect_url) { "not a URL" }

    it "returns a 404" do
      get root_path

      expect(response).to have_http_status(:not_found)
      expect(response.headers["Location"]).to be_nil
    end
  end
end
