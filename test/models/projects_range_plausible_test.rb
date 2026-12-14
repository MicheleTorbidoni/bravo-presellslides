# frozen_string_literal: true

require "test_helper"

class ProjectsRangePlausibleTest < ActiveSupport::TestCase
  setup do
    @real = ContentConfig.projects_range[:projects]
    @min, @max = @real.map { |p| p[:total] }.minmax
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

  test "is stable: the same invoices on every call" do
    assert_equal @plausible, ProjectsRange::Plausible.generate(@real)
    assert_equal @plausible, ContentConfig.projects_range[:plausible_projects]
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

  test "Resources never exceed the highest real Resources (the scale of the orange bars)" do
    max_resources = @real.map { |p| p[:resources] }.max
    assert(@plausible.all? { |p| p[:resources] <= max_resources })
  end

  test "employees and revenue stay nil while the real projects lack them" do
    assert(@real.all? { |p| p[:employees].nil? && p[:revenue].nil? })
    assert(@plausible.all? { |p| p[:employees].nil? && p[:revenue].nil? })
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
