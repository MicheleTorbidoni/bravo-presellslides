# frozen_string_literal: true

require "test_helper"

class ProjectsRangePlausibleTest < ActiveSupport::TestCase
  setup do
    @real = ContentConfig.projects_range[:projects]
    @min, @max = @real.map { |p| p[:total] }.minmax
    @plausible = ProjectsRange::Plausible.generate(@real)
  end

  test "generates 24 invoices strictly inside the real range, so min and max never change" do
    assert_equal 24, @plausible.size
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

  test "follows the real clusters: most invoices sit close to a real project" do
    sigma = (@max - @min) * ProjectsRange::Plausible::SIGMA_RATIO
    near = @plausible.count do |p|
      @real.any? { |r| (r[:total] - p[:total]).abs <= 2 * sigma }
    end
    assert_operator near, :>=, (@plausible.size * 0.6).ceil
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
