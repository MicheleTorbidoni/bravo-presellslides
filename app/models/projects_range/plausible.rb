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
# Distribution — an adaptive kernel-density estimate over the real totals, so
# the plausible invoices reproduce where the real ones are denser or sparser:
# - each one is born next to a real project picked at random (every real one
#   equally likely, so crowded zones get proportionally more);
# - the gaussian spread around it is that project's local spacing (distance to
#   its 2nd-nearest real neighbour, clamped to 1.5–6% of the range): tight in
#   the dense zones, wider around isolated projects, which therefore yield a
#   few scattered bars instead of new clusters;
# - every total is strictly inside (min, max) of the real ones, so the min/max
#   labels never move.
# Resources share is uniform in 20–55% (capped so Resources never exceed the
# highest real Resources: the orange bars are drawn in value on that scale);
# the year is uniform in 2022–2026.
# Employees / revenue follow the completeness of the real data: nil while the
# real projects lack them, plausible values (a real one ±25%) once they exist.
module ProjectsRange
  module Plausible
    # Fixed for stability. Picked (among seeds 1–2000) as the one whose
    # histogram best matches the real one scaled to COUNT, on today's data; any
    # seed follows the real density, this one just minimises sampling noise.
    SEED = 1777
    COUNT = 36
    NEIGHBOUR = 2 # local spacing = distance to the 2nd-nearest real total
    SIGMA_MIN_RATIO = 0.015
    SIGMA_MAX_RATIO = 0.06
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
      sigmas = local_sigmas(totals, span)
      max_resources = real_projects.map { |p| p[:resources] }.max

      Array.new(count) do |i|
        total = draw_total(rng, totals, sigmas, min, max)
        share = rng.rand(SHARE_RANGE)
        resources = [ (total * share).round, max_resources ].min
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

    # The kernel bandwidth of each real total: its distance to the NEIGHBOUR-th
    # nearest other real total, clamped to SIGMA_MIN/MAX_RATIO of the range.
    def local_sigmas(totals, span)
      totals.map do |t|
        distances = totals.map { |o| (o - t).abs }.sort.drop(1) # drop itself
        spacing = distances[[ NEIGHBOUR, distances.size ].min - 1]
        spacing.clamp(span * SIGMA_MIN_RATIO, span * SIGMA_MAX_RATIO)
      end
    end

    # A total strictly inside (min, max), rounded to ROUND_TO; redrawn until it is.
    def draw_total(rng, totals, sigmas, min, max)
      loop do
        i = rng.rand(totals.size)
        raw = totals[i] + gaussian(rng) * sigmas[i]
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
