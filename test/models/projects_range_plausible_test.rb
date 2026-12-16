# frozen_string_literal: true

require "test_helper"

class ProjectsRangePlausibleTest < ActiveSupport::TestCase
  setup do
    @real = ContentConfig.projects_range[:projects]
    @min, @max = @real.map { |p| p[:total] }.minmax
    @bands = [ { from: 56_000, to: 85_400, count: 6 } ]
    # The density-driven invoices alone (no fill-in bands).
    @plausible = ProjectsRange::Plausible.generate(@real)
  end

  test "generates 36 invoices strictly inside the real range, so min and max never change" do
    assert_equal 36, @plausible.size
    @plausible.each do |p|
      assert_operator p[:total], :>, @min
      assert_operator p[:total], :<, @max
    end
    combined = (@real + @plausible).map { |p| p[:total] }
    assert_equal [ @min, @max ], combined.minmax
  end

  test "each invoice is internally consistent and plausible" do
    @plausible.each do |p|
      assert_equal p[:total], p[:resources] + p[:analysis_services]
      assert_in_delta p[:resources].fdiv(p[:total]), p[:resources_share], 0.0001
      assert_includes 0.195..0.555, p[:resources_share]
      assert_includes 2022..2026, p[:year]
      assert_match(/\AS\d{2}\z/, p[:id])
    end
    assert_equal @plausible.size, @plausible.map { |p| p[:id] }.uniq.size
  end

  test "each invoice has a plausible Canone, within the total and the real shares ±20%" do
    real_shares = @real.map { |p| p[:subscription_share] }
    lo = real_shares.min * 0.8 - 0.001
    hi = real_shares.max * 1.2 + 0.001
    ContentConfig.projects_range[:plausible_projects].each do |p|
      assert_operator p[:subscription], :>, 0
      assert_operator p[:subscription], :<=, p[:analysis_services]
      assert_equal p[:analysis_services] - p[:subscription], p[:analysis_net]
      assert_operator p[:resources] + p[:subscription], :<=, p[:total]
      assert_in_delta p[:subscription].fdiv(p[:total]), p[:subscription_share], 0.0001
      assert_includes lo..hi, p[:subscription_share]
    end
  end

  test "plausible invoices get a month within their year and no company name" do
    ContentConfig.projects_range[:plausible_projects].each do |p|
      assert_match(/\A\d{4}-\d{2}\z/, p[:date])
      assert_equal p[:year], p[:date][0, 4].to_i
      assert_nil p[:company]
    end
  end

  test "is stable: the same invoices on every call" do
    assert_equal @plausible, ProjectsRange::Plausible.generate(@real)
    configured = ContentConfig.projects_range[:plausible_projects]
    assert_equal configured, ProjectsRange::Plausible.generate(@real, bands: @bands)
  end

  test "the configured fill-in band adds 6 invoices between € 56.000 and € 85.400, spread across it" do
    configured = ContentConfig.projects_range[:plausible_projects]
    assert_equal 42, configured.size

    # The density-driven invoices are untouched by the band...
    assert_equal @plausible, configured.first(36)

    # ...and the band ones sit inside it, one per sixth (no clumps).
    band = configured.last(6)
    band.each do |p|
      assert_operator p[:total], :>=, 56_000
      assert_operator p[:total], :<=, 85_400
      assert_equal p[:total], p[:resources] + p[:analysis_services]
      assert_includes 2022..2026, p[:year]
    end
    slot = (85_400 - 56_000) / 6.0
    slots = band.map { |p| ((p[:total] - 56_000) / slot).floor.clamp(0, 5) }
    assert_equal (0..5).to_a, slots.sort
  end

  test "a fill-in band is clipped strictly inside the real range" do
    wide = ProjectsRange::Plausible.generate(@real, bands: [ { from: 0, to: 200_000, count: 10 } ])
    wide.last(10).each do |p|
      assert_operator p[:total], :>, @min
      assert_operator p[:total], :<, @max
    end
  end

  test "reproduces the real density: crowded zones get more, empty zones stay empty" do
    bins = 12
    width = (@max - @min).fdiv(bins)
    histogram = lambda do |projects|
      counts = Array.new(bins, 0)
      projects.each { |p| counts[[ ((p[:total] - @min) / width).floor, bins - 1 ].min] += 1 }
      counts
    end
    real = histogram.call(@real)
    plausible = histogram.call(@plausible)
    scale = @plausible.size.fdiv(@real.size)

    real.zip(plausible).each_with_index do |(r, pl), i|
      # Zones with no real project get no plausible invoice either...
      assert_equal 0, pl, "bin #{i} has no real project but #{pl} plausible ones" if r.zero?
      # ...and the others are filled in proportion to the real ones.
      assert_in_delta r * scale, pl, [ 3, r * scale * 0.6 ].max, "bin #{i}: real #{r}, plausible #{pl}"
    end
  end


  test "employees and revenue stay nil while the real projects lack them" do
    bare = @real.map { |p| p.merge(employees: nil, revenue: nil) }
    assert(ProjectsRange::Plausible.generate(bare).all? { |p| p[:employees].nil? && p[:revenue].nil? })
  end

  test "employees and revenue follow the real data without moving any bar" do
    bare = @real.map { |p| p.merge(employees: nil, revenue: nil) }
    without = ProjectsRange::Plausible.generate(bare)
    strip = ->(list) { list.map { |p| p.except(:employees, :revenue) } }
    assert_equal strip.call(without), strip.call(@plausible)

    emp = @real.filter_map { |p| p[:employees] }
    rev = @real.filter_map { |p| p[:revenue] }
    assert(@plausible.all? { |p| p[:revenue] })
    assert_operator @plausible.count { |p| p[:employees] }, :>=, (@plausible.size * 0.75).floor
    @plausible.each do |p|
      assert_includes (emp.min * 0.75).floor..(emp.max * 1.25).ceil, p[:employees] if p[:employees]
      assert_includes (rev.min * 0.75 - 10_000)..(rev.max * 1.25 + 10_000), p[:revenue]
    end
  end

  test "employees and revenue get plausible values once the real projects have them" do
    real = @real.map { |p| p.merge(employees: 40, revenue: 5_000_000) }
    plausible = ProjectsRange::Plausible.generate(real)
    plausible.each do |p|
      assert_includes 30..50, p[:employees]
      assert_includes 3_750_000..6_250_000, p[:revenue]
    end
  end
end
