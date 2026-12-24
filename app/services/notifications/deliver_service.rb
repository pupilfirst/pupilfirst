module Notifications
  class DeliverService
    def initialize(notification)
      @notification = notification
    end

    def deliver
      return if @notification.blank?

      return if @notification.recipient.webpush_subscription.blank?

      begin
        WebPush.payload_send(
          message: JSON.generate(message),
          endpoint: @notification.recipient.webpush_subscription["endpoint"],
          p256dh: @notification.recipient.webpush_subscription["p256dh"],
          auth: @notification.recipient.webpush_subscription["auth"],
          vapid: vapid_keys,
          ssl_timeout: 5,
          open_timeout: 5,
          read_timeout: 5
        )
      rescue WebPush::InvalidSubscription,
             WebPush::ExpiredSubscription,
             WebPush::Unauthorized
        @notification.recipient.update!(webpush_subscription: {})
      end
    end

    private

    def vapid_keys
      subject = ENV["VAPID_SUBJECT"].presence
      if subject.blank? && Settings.default_sender_email_address.present?
        subject = "mailto:#{Settings.default_sender_email_address}"
      end
      raise ArgumentError, "Set VAPID_SUBJECT or DEFAULT_SENDER_EMAIL_ADDRESS" if subject.blank?

      {
        subject: subject,
        public_key: Settings.vapid_public_key,
        private_key: Settings.vapid_private_key
      }
    end

    def message
      {
        title: @notification.message,
        icon: "/favicon.ico",
        tag: @notification.id
      }
    end
  end
end
