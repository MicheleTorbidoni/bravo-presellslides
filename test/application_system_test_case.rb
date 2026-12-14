require "test_helper"

# Chrome 158+ rejects the wildcard origin Capybara 3.40 passes to
# Storage.clearDataForOrigin in ChromeDriver#reset! ("* is not a valid URL"),
# which errors every system test on teardown. When that happens, fall back to
# clearing cookies browser-wide and storage for the test server's origin (the
# only origin the tests visit). Remove once Capybara ships a fix.
module ChromeResetWildcardOriginFix
  private
    def execute_cdp(cmd, params = {})
      super
    rescue Selenium::WebDriver::Error::InvalidArgumentError
      raise unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

      super("Network.clearBrowserCookies")
      server = Capybara.current_session.server
      if server
        super(cmd, params.merge(origin: "http://#{server.host}:#{server.port}"))
      end
    end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetWildcardOriginFix)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]
end
