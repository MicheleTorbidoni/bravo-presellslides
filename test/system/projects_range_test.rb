# frozen_string_literal: true

require "application_system_test_case"

# Fase 9 / M21 — the "Range dei progetti" page: reachable from the main nav,
# it plots the 16 real projects on a linear strip with the min/max labels.
class ProjectsRangeTest < ApplicationSystemTestCase
  setup do
    @user = users(:one)
    visit login_path
    react_fill "email", @user.email
    react_fill "password", "password"
    page.execute_script("arguments[0].click()", find("button", text: "Log in"))
    assert_current_path presale_sessions_path, wait: 5
  end

  def react_fill(field, value)
    input = find("input[name='#{field}'], ##{field}", match: :first)
    page.execute_script(<<~JS, input, value)
      const el = arguments[0]
      const setter = Object.getOwnPropertyDescriptor(
        window.HTMLInputElement.prototype, "value"
      ).set
      setter.call(el, arguments[1])
      el.dispatchEvent(new Event("input", { bubbles: true }))
    JS
  end

  test "the nav entry opens the page with intro, legend, 16 bars and the min/max labels" do
    find("aside a", text: "Range progetti").click
    assert_current_path projects_range_path, wait: 5

    assert_selector "h1", text: "Range dei progetti"
    assert_text "Ogni barra è un progetto Bravo concluso."
    assert_text "Analisi e Servizi"
    assert_text "quota sul totale"
    assert_selector "[data-project-id]", count: 16
    assert_selector "[data-testid='range-min']", text: "€ 9.000"
    assert_selector "[data-testid='range-max']", text: "€ 90.420"
    assert_selector "aside a[aria-current='page']", text: "Range progetti"

    # Linear scale: the cheapest project sits left of the most expensive one.
    left_of = ->(id) { page.evaluate_script("document.querySelector('[data-project-id=\"#{id}\"]').getBoundingClientRect().left") }
    assert_operator left_of.call("P14"), :<, left_of.call("P02")

    set_theme("light")
    assert_no_selector "html.dark"
    page.save_screenshot("tmp/screenshots/projects-range-desktop-light.png")
    set_theme("dark")
    assert_selector "html.dark"
    page.save_screenshot("tmp/screenshots/projects-range-desktop-dark.png")
  ensure
    set_theme("light")
  end

  # Theme is chosen client-side (localStorage "bm-ds-theme", applied as the
  # .dark class on <html> by the ThemeToggle bootstrap script).
  def set_theme(theme)
    page.execute_script("localStorage.setItem('bm-ds-theme', arguments[0])", theme)
    visit current_path
  end

  test "at phone width the page has no horizontal scroll" do
    page.driver.browser.manage.window.resize_to(390, 900)
    visit projects_range_path
    assert_selector "[data-project-id]", count: 16
    overflow = page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
    assert_operator overflow, :<=, 0
    set_theme("light")
    page.save_screenshot("tmp/screenshots/projects-range-mobile-light.png")
    set_theme("dark")
    page.save_screenshot("tmp/screenshots/projects-range-mobile-dark.png")
  ensure
    set_theme("light")
    page.driver.browser.manage.window.resize_to(1400, 1400)
  end
end
