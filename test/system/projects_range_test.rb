# frozen_string_literal: true

require "application_system_test_case"

# Fase 9 — the "Range dei progetti" page. M21: reachable from the main nav, it
# plots the real projects on a linear strip with the min/max labels. M22: hover
# tooltip and the discreet toggle adding the plausible invoices (on by default).
class ProjectsRangeTest < ApplicationSystemTestCase
  REAL = 16
  PLAUSIBLE = 42

  setup do
    @user = users(:one)
    # Desktop width (the nav rail is hidden below lg): don't depend on the
    # phone-width test having restored the window.
    page.driver.browser.manage.window.resize_to(1400, 1400)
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

  # Theme is chosen client-side (localStorage "bm-ds-theme", applied as the
  # .dark class on <html> by the ThemeToggle bootstrap script).
  def set_theme(theme)
    page.execute_script("localStorage.setItem('bm-ds-theme', arguments[0])", theme)
    visit current_path
  end

  def hover_bar(id)
    bar = find("[data-project-id='#{id}']")
    page.driver.browser.action.move_to(bar.native).perform
    assert_selector "[data-project-id='#{id}'][data-active]"
    find("[data-testid='range-tooltip']")
  end

  def tooltip_inside_viewport?
    page.evaluate_script(<<~JS)
      (() => {
        const r = document.querySelector("[data-testid='range-tooltip']").getBoundingClientRect()
        return r.left >= 0 && r.right <= document.documentElement.clientWidth && r.top >= 0
      })()
    JS
  end

  def bar_layout
    page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll("[data-project-id]")).map((el) => [el.dataset.projectId, el.style.left])
    JS
  end

  test "the nav entry opens the page with intro, legend, the bars and the min/max labels" do
    find("aside a", text: "Range progetti").click
    assert_current_path projects_range_path, wait: 5

    assert_selector "h1", text: "Range dei progetti"
    assert_text "Ogni barra è un progetto Bravo concluso."
    assert_text "Analisi e Servizi"
    assert_text "quota sul totale"
    assert_text "Canone"
    assert_selector "[data-project-id]", count: REAL + PLAUSIBLE
    assert_selector "[data-testid='plausible-toggle'][aria-pressed='true']"
    assert_selector "[data-testid='range-min']", text: "€ 9.000"
    assert_selector "[data-testid='range-max']", text: "€ 90.420"
    assert_selector "aside a[aria-current='page']", text: "Range progetti"

    # Linear scale: the cheapest project sits left of the most expensive one.
    left_of = ->(id) { page.evaluate_script("document.querySelector('[data-project-id=\"#{id}\"]').getBoundingClientRect().left") }
    assert_operator left_of.call("P14"), :<, left_of.call("P02")

    # The orange bar is the Resources share of the total: P04 (47.260 / 85.500)
    # and P14 (5.000 / 9.000).
    ratio = ->(id) do
      page.evaluate_script(<<~JS)
        (() => {
          const bar = document.querySelector('[data-project-id="#{id}"]')
          return bar.querySelector('[data-resources-bar]').getBoundingClientRect().height / bar.getBoundingClientRect().height
        })()
      JS
    end
    assert_in_delta 47_260.0 / 85_500, ratio.call("P04"), 0.02
    assert_in_delta 5000.0 / 9000, ratio.call("P14"), 0.02

    # The blue Canone bar sits on top of the orange one, as tall as the Canone
    # share of the total: P04 10.000 / 85.500.
    blue = page.evaluate_script(<<~JS)
      (() => {
        const bar = document.querySelector('[data-project-id="P04"]')
        const orange = bar.querySelector('[data-resources-bar]').getBoundingClientRect()
        const sub = bar.querySelector('[data-subscription-bar]').getBoundingClientRect()
        return [sub.height / bar.getBoundingClientRect().height, Math.abs(sub.bottom - orange.top)]
      })()
    JS
    assert_in_delta 10_000.0 / 85_500, blue[0], 0.02
    assert_operator blue[1], :<, 1.5
  end

  test "hovering a bar highlights it and opens the tooltip, always inside the screen" do
    visit projects_range_path
    set_theme("light")

    # A central bar (P07, € 53.512).
    tip = hover_bar("P07")
    assert_includes tip.text, "€ 53.512"
    assert_includes tip.text, "feb 2024" # month and year of the invoice
    assert_includes tip.text, "Analisi e Servizi"
    assert_includes tip.text, "€ 25.612" # Analisi e Servizi without the Canone
    # Each component also as a share of the total: 25.612 / 5.000 / 22.900 of 53.512.
    assert_includes tip.text, "48%"
    assert_includes tip.text, "9%"
    assert_includes tip.text, "43%"
    assert_includes tip.text, "Canone"
    assert_includes tip.text, "€ 5.000"
    assert_includes tip.text, "€ 22.900"
    assert_includes tip.text, "Dipendenti"
    assert_includes tip.text, "Fatturato"
    assert_includes tip.text, "240"
    assert_includes tip.text, "28,4M"
    assert tooltip_inside_viewport?
    assert_selector "[data-project-id].opacity-40", minimum: REAL
    page.save_screenshot("tmp/screenshots/projects-range-m22-tooltip-center-light.png")

    # The extreme bars: the tooltip shifts inwards instead of leaving the screen.
    tip = hover_bar("P14")
    assert_includes tip.text, "€ 9.000"
    assert_includes tip.text, "42M"
    assert tooltip_inside_viewport?
    # P15 has no headcount yet: shown as "n.d.".
    tip = hover_bar("P15")
    assert_includes tip.text, "n.d."
    assert_includes tip.text, "6,3M"
    tip = hover_bar("P02")
    assert_includes tip.text, "€ 90.420"
    assert tooltip_inside_viewport?
    page.save_screenshot("tmp/screenshots/projects-range-m22-tooltip-edge-light.png")

    # Leaving the strip closes it.
    page.driver.browser.action.move_to(find("h1").native).perform
    assert_no_selector "[data-testid='range-tooltip']"

    set_theme("dark")
    hover_bar("P07")
    page.save_screenshot("tmp/screenshots/projects-range-m22-tooltip-center-dark.png")
    hover_bar("P02")
    assert tooltip_inside_viewport?
    page.save_screenshot("tmp/screenshots/projects-range-m22-tooltip-edge-dark.png")
  ensure
    set_theme("light")
  end

  test "the toggle removes the plausible invoices without moving min and max; reload restores them identically" do
    visit projects_range_path
    before = bar_layout
    assert_equal REAL + PLAUSIBLE, before.size

    find("[data-testid='plausible-toggle']").click
    assert_selector "[data-testid='plausible-toggle'][aria-pressed='false']"
    assert_selector "[data-project-id]", count: REAL
    assert_selector "[data-testid='range-min']", text: "€ 9.000"
    assert_selector "[data-testid='range-max']", text: "€ 90.420"
    # Switching theme reloads the page: the toggle is on again, turn it off.
    set_theme("light")
    find("[data-testid='plausible-toggle']").click
    assert_selector "[data-project-id]", count: REAL
    page.save_screenshot("tmp/screenshots/projects-range-m22-real-only.png")

    visit projects_range_path
    assert_selector "[data-testid='plausible-toggle'][aria-pressed='true']"
    assert_selector "[data-project-id]", count: REAL + PLAUSIBLE
    assert_equal before, bar_layout
  end

  test "the revenue and employees histograms are aligned with the bars and share the hover" do
    visit projects_range_path
    set_theme("light")
    assert_selector "[data-testid='revenue-toggle'][aria-pressed='false']"
    assert_selector "[data-testid='employees-toggle'][aria-pressed='false']"
    assert_no_selector "[data-testid='revenue-histogram']"

    find("[data-testid='revenue-toggle']").click
    find("[data-testid='employees-toggle']").click
    assert_selector "[data-testid='revenue-histogram'] [data-histogram-id]", count: REAL + PLAUSIBLE
    # Only P15 lacks employees among the real projects; plausible ones follow
    # the same completeness, so a few columns are missing here.
    assert_no_selector "[data-testid='employees-histogram'] [data-histogram-id='P15']"
    assert_selector "[data-testid='revenue-histogram'] [data-histogram-id='P15']"

    # Same x as the bar above.
    x = ->(sel) { page.evaluate_script("(() => { const r = document.querySelector(#{sel.to_json}).getBoundingClientRect(); return r.left + r.width / 2 })()") }
    assert_in_delta x.call("[data-project-id='P07']"), x.call("[data-testid='revenue-histogram'] [data-histogram-id='P07']"), 1
    assert_in_delta x.call("[data-project-id='P07']"), x.call("[data-testid='employees-histogram'] [data-histogram-id='P07']"), 1

    # Y axis: five labelled ticks per chart (bottom, quartiles, top).
    assert_selector "[data-testid='revenue-histogram'] [data-axis-tick]", count: 5
    assert_selector "[data-testid='employees-histogram'] [data-axis-tick]", count: 5

    # Hovering a bar highlights its columns in both histograms and shows their values.
    hover_bar("P07")
    assert_selector "[data-testid='revenue-histogram-value']", text: "28,4M"
    assert_selector "[data-testid='employees-histogram-value']", text: "240"
    assert_selector "[data-testid='revenue-histogram'] [data-histogram-id='P07'][data-active]"
    assert_selector "[data-testid='employees-histogram'] [data-histogram-id='P07'][data-active]"
    page.save_screenshot("tmp/screenshots/projects-range-histograms-light.png")

    # And hovering a column highlights the bar above.
    column = find("[data-testid='revenue-histogram'] [data-histogram-id='P14']")
    page.driver.browser.action.move_to(column.native).perform
    assert_selector "[data-project-id='P14'][data-active]"
    assert_selector "[data-testid='employees-histogram'] [data-histogram-id='P14'][data-active]"

    set_theme("dark")
    find("[data-testid='revenue-toggle']").click
    find("[data-testid='employees-toggle']").click
    hover_bar("P02")
    page.save_screenshot("tmp/screenshots/projects-range-histograms-dark.png")
  ensure
    set_theme("light")
  end

  test "the histograms can be drawn as a curve and overlaid with the linear-growth line" do
    visit projects_range_path
    set_theme("light")
    # The curve and trend toggles only appear once a histogram is shown.
    assert_no_selector "[data-testid='curve-toggle']"
    assert_no_selector "[data-testid='trend-toggle']"

    find("[data-testid='revenue-toggle']").click
    find("[data-testid='employees-toggle']").click
    assert_selector "[data-testid='curve-toggle'][aria-pressed='false']"
    assert_no_selector "[data-testid='revenue-histogram-curve']"

    find("[data-testid='curve-toggle']").click
    assert_selector "[data-testid='revenue-histogram-curve']"
    assert_selector "[data-testid='employees-histogram-curve']"
    # One dot per project with a value, still aligned with the bar above.
    assert_selector "[data-testid='revenue-histogram'] [data-histogram-id]", count: REAL + PLAUSIBLE
    x = ->(sel) { page.evaluate_script("(() => { const r = document.querySelector(#{sel.to_json}).getBoundingClientRect(); return r.left + r.width / 2 })()") }
    assert_in_delta x.call("[data-project-id='P07']"), x.call("[data-testid='revenue-histogram'] [data-histogram-id='P07']"), 1

    find("[data-testid='trend-toggle']").click
    hover_bar("P04")
    assert_selector "[data-testid='revenue-histogram-value']", text: "14,8M"
    assert_selector "[data-testid='employees-histogram-value']", text: "71"
    assert_selector "[data-testid='revenue-histogram-trend']"
    assert_selector "[data-testid='employees-histogram-trend']"

    hover_bar("P07")
    assert_selector "[data-testid='revenue-histogram'] [data-histogram-id='P07'][data-active]"
    assert_selector "[data-testid='employees-histogram'] [data-histogram-id='P07'][data-active]"
    page.save_screenshot("tmp/screenshots/projects-range-curve-trend-light.png")

    # Back to columns: the trend line stays.
    find("[data-testid='curve-toggle']").click
    assert_no_selector "[data-testid='revenue-histogram-curve']"
    assert_selector "[data-testid='revenue-histogram-trend']"
    hover_bar("P07")
    page.save_screenshot("tmp/screenshots/projects-range-bars-trend-light.png")

    set_theme("dark")
    find("[data-testid='revenue-toggle']").click
    find("[data-testid='employees-toggle']").click
    find("[data-testid='curve-toggle']").click
    find("[data-testid='trend-toggle']").click
    hover_bar("P02")
    page.save_screenshot("tmp/screenshots/projects-range-curve-trend-dark.png")
  ensure
    set_theme("light")
  end

  test "the settings dialog shows the company and squeezes the dates into the last X months, and is remembered" do
    visit projects_range_path
    page.execute_script("localStorage.removeItem('projects-range-settings')")
    set_theme("light")

    tip = hover_bar("P07")
    assert_includes tip.text, "feb 2024"
    assert_not_includes tip.text, "VED SRL"

    find("[data-testid='settings-button']").click
    within("[data-testid='settings-dialog']") do
      assert_text "Impostazioni"
      find("input[name='show_company']").click
      fill_in "months_window", with: "12"
    end
    page.save_screenshot("tmp/screenshots/projects-range-settings-light.png")
    find("body").send_keys(:escape)
    assert_no_selector "[data-testid='settings-dialog']"

    tip = hover_bar("P07")
    assert_includes tip.text, "VED SRL"
    # Real feb 2024 → squeezed into the last 12 months (from dic 2026).
    months = %w[gen feb mar apr mag giu lug ago set ott nov dic]
    month_index = lambda do |label|
      m, y = label.split
      y.to_i * 12 + months.index(m)
    end
    today = month_index.call("#{months[Date.current.month - 1]} #{Date.current.year}")
    shown = month_index.call(find("[data-testid='tooltip-month']").text)
    assert_operator today - shown, :<=, 12
    assert_operator today - shown, :>=, 0
    page.save_screenshot("tmp/screenshots/projects-range-settings-tooltip-light.png")

    # An old invoice (P02, giu 2022) stays within 12 months and remains older
    # than a recent one (P14, giu 2026): the order is preserved.
    p02 = month_index.call(hover_bar("P02").find("[data-testid='tooltip-month']").text)
    p14 = month_index.call(hover_bar("P14").find("[data-testid='tooltip-month']").text)
    assert_operator today - p02, :<=, 12
    assert_operator p14, :>, p02

    # A plausible invoice shows no company.
    plausible = hover_bar("S01")
    assert_equal "", plausible.find("[data-testid='tooltip-company']", visible: :all).text(:all).strip

    # Remembered after a reload.
    visit projects_range_path
    assert_includes hover_bar("P07").text, "VED SRL"
  ensure
    page.execute_script("localStorage.removeItem('projects-range-settings')")
    set_theme("light")
  end

  test "at phone width the page has no horizontal scroll" do
    page.driver.browser.manage.window.resize_to(390, 900)
    visit projects_range_path
    assert_selector "[data-project-id]", count: REAL + PLAUSIBLE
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
