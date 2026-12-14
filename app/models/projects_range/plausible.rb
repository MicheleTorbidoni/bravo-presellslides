# frozen_string_literal: true

# Fase 9 / M22 — "fatture verosimili" for the Range dei progetti page.
#
# The page's purpose is communicative, not certifying: an icon toggle (on by
# default) adds plausible invoices to the real ones so the strip reads denser.
# They are never stored: they are generated here from the real projects with a
# fixed seed, so every request (SSR and client alike) gets the same list — no
# hydration mismatch, identical on every visit. They only change when the real
# data in content/config/projects-range.json changes.
#
# Distribution (a kernel-density estimate over the real totals):
# - ~75% are born next to a random real project (gaussian jitter, σ ≈ 4% of the
#   range), so the existing clusters get denser;
# - ~25% are uniform over the range, so a few land in the empty zones;
# - every total is strictly inside (min, max) of the real ones, so the min/max
#   labels never move.
# Resources share is uniform in 20–55%, the year uniform in 2022–2026.
# Employees / revenue follow the completeness of the real data: nil while the
# real projects lack them, plausible values (a real one ±25%) once they exist.
module ProjectsRange
  module Plausible
    SEED = 20_261_214
    COUNT = 24
    CLUSTER_RATIO = 0.75
    SIGMA_RATIO = 0.04
    SHARE_RANGE = (0.20..0.55)
    YEARS = (2022..2026)
    ROUND_TO = 50
    JITTER = 0.25

    module_function

    # real_projects: [{ total:, employees:, revenue:, … }] (see
    # ContentConfig.projects_range). Returns [{ id: "S01", year:, resources:,
    # analysis_services:, total:, resources_share:, employees:, revenue: }].
    def generate(real_projects, count: COUNT, seed: SEED)
      totals = real_projects.map { |p| p[:total] }
      return [] if totals.size < 2

      min, max = totals.minmax
      span = max - min
      return [] unless span.positive?

      rng = Random.new(seed)
      sigma = span * SIGMA_RATIO

      Array.new(count) do |i|
        total = draw_total(rng, totals, min, max, sigma)
        share = rng.rand(SHARE_RANGE)
        resources = (total * share).round
        {
          id: format("S%02d", i + 1),
          year: rng.rand(YEARS),
          resources: resources,
          analysis_services: total - resources,
          total: total,
          resources_share: resources.fdiv(total),
          employees: plausible_value(rng, real_projects, :employees)&.round,
          revenue: plausible_value(rng, real_projects, :revenue)&.round(-4)
        }
      end
    end

    # A total strictly inside (min, max), rounded to ROUND_TO; redrawn until it is.
    def draw_total(rng, totals, min, max, sigma)
      loop do
        raw =
          if rng.rand < CLUSTER_RATIO
            totals.sample(random: rng) + gaussian(rng) * sigma
          else
            rng.rand(min.to_f..max.to_f)
          end
        rounded = (raw / ROUND_TO).round * ROUND_TO
        return rounded if rounded > min && rounded < max
      end
    end

    # Standard normal sample (Box–Muller).
    def gaussian(rng)
      u1 = 1.0 - rng.rand # (0, 1]
      u2 = rng.rand
      Math.sqrt(-2.0 * Math.log(u1)) * Math.cos(2.0 * Math::PI * u2)
    end

    # nil when no real project has the field; otherwise, with probability equal
    # to the share of real projects that have it, a real value jittered ±25%.
    def plausible_value(rng, real_projects, key)
      known = real_projects.filter_map { |p| p[key] }
      draw = rng.rand # always consumed, so the sequence stays stable
      return nil if known.empty? || draw >= known.size.fdiv(real_projects.size)

      known.sample(random: rng) * (1 + rng.rand(-JITTER..JITTER))
    end
  end
end
