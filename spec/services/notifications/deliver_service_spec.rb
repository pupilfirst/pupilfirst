require "rails_helper"

RSpec.describe Notifications::DeliverService do
  let(:notification) { build_stubbed :notification }
  let(:subscription) do
    { "endpoint" => "https://push.example.org/notification", "p256dh" => "key", "auth" => "auth" }
  end

  before do
    allow(notification.recipient).to receive(:webpush_subscription).and_return(subscription)
    allow(Settings).to receive(:default_sender_email_address).and_return("operator@example.org")
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("VAPID_SUBJECT").and_return(vapid_subject)
  end

  context "without a configured VAPID subject" do
    let(:vapid_subject) { nil }

    it "uses the operator's configured sender email" do
      expect(WebPush).to receive(:payload_send).with(
        hash_including(vapid: hash_including(subject: "mailto:operator@example.org"))
      )

      described_class.new(notification).deliver
    end
  end

  context "with a configured VAPID subject" do
    let(:vapid_subject) { "https://operator.example.org/contact" }

    it "uses the explicit contact URI" do
      expect(WebPush).to receive(:payload_send).with(
        hash_including(vapid: hash_including(subject: vapid_subject))
      )

      described_class.new(notification).deliver
    end
  end
end
