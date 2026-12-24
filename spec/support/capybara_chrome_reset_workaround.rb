# frozen_string_literal: true

# Chrome 158+ rejects Capybara 3.39.2's Storage.clearDataForOrigin call with
# origin: '*' during ChromeDriver#reset! (invalid argument: * is not a valid
# URL). When that raises, cookies/storage are not cleared and sessions leak
# between system specs.
#
# This prepend mirrors upstream Capybara PR #2868, plus the base driver's
# `navigated` guard so beforeunload dialogs cannot re-trigger navigate in an
# infinite alert-retry loop. Prefer removing this file once Capybara ships the
# fix.
# See: https://github.com/teamcapybara/capybara/issues/2865
# See: https://github.com/teamcapybara/capybara/pull/2868

require "capybara/selenium/driver"
require "capybara/selenium/driver_specializations/chrome_driver"

module CapybaraChromeResetWorkaround
  def reset!
    # Use instance variable directly so we avoid starting the browser just to
    # reset the session
    return unless @browser

    switch_to_window(window_handles.first)
    window_handles.slice(1..).each { |win| close_window(win) }
    return super if chromedriver_version < 73

    timer = Capybara::Helpers.timer(expire_in: 10)
    navigated = false
    origin = nil
    alert_retries = 0

    begin
      # Only navigate once. Re-navigating after accepting a beforeunload
      # dialog can retrigger the dialog forever (base Driver uses this same
      # guard; ChromeDriver's specialized reset! historically did not).
      unless navigated
        origin = safe_current_origin
        clear_storage unless uniform_storage_clear?
        @browser.navigate.to("about:blank")
        navigated = true
      end
      wait_for_empty_page(timer)
    rescue *unhandled_alert_errors
      alert_retries += 1
      raise if alert_retries > 5

      accept_unhandled_reset_alert
      retry
    end

    clear_browser_data(origin)
  rescue Selenium::WebDriver::Error::TimeoutError,
         Selenium::WebDriver::Error::WebDriverError
    # If chromedriver is wedged (e.g. modal blocked a command past the HTTP
    # read timeout configured on the driver), drop the browser so the next
    # example can start clean instead of hanging the suite.
    quit
  end

  private

  def clear_browser_data(origin)
    execute_cdp(
      "Storage.clearDataForOrigin",
      origin: "*",
      storageTypes: storage_types_to_clear
    )
  rescue Selenium::WebDriver::Error::InvalidArgumentError
    # Chrome 158+ rejects the '*' origin, so clear all cookies and the
    # storage of the page being reset.
    execute_cdp("Network.clearBrowserCookies")
    return unless origin && clear_all_storage?

    execute_cdp(
      "Storage.clearDataForOrigin",
      origin: origin,
      storageTypes: "local_storage"
    )
  end

  def safe_current_origin
    current_origin
  rescue *unhandled_alert_errors
    nil
  end

  def current_origin
    origin = Addressable::URI.parse(current_url)&.origin
    origin if origin&.start_with?("http")
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(
  CapybaraChromeResetWorkaround
)
