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
# Resources share is uniform in 20–55%, the year uniform in 2022–2026.
# The Canone (subscription) share of the total is a real one picked at random,
# jittered ±20% — drawn from its own random stream (seed + 2), so adding it did
# not move any of the existing invoices; it never exceeds what is left after
# Resources.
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
    SUBSCRIPTION_JITTER = 0.20

    module_function

    # real_projects: [{ total:, employees:, revenue:, … }] (see
    # ContentConfig.projects_range). Returns [{ id: "S01", year:, resources:,
    # analysis_services:, total:, resources_share:, employees:, revenue: }].
    #
    # bands: optional fill-in bands from projects-range.json
    # ([{ from:, to:, count: }]) that add `count` extra invoices inside an
    # otherwise empty zone, on top of the density-driven ones. They use their
    # own random stream (seed + 1), so adding or tweaking a band never changes
    # the density-driven invoices. Within a band they are stratified: the band
    # is split into `count` equal slots and one invoice falls at a random point
    # of each — irregular, but without clumps.
    def generate(real_projects, count: COUNT, seed: SEED, bands: [])
      totals = real_projects.map { |p| p[:total] }
      return [] if totals.size < 2

      min, max = totals.minmax
      span = max - min
      return [] unless span.positive?

      rng = Random.new(seed)
      sigmas = local_sigmas(totals, span)

      density = Array.new(count) do |i|
        build(rng, draw_total(rng, totals, sigmas, min, max), i, real_projects)
      end

      band_rng = Random.new(seed + 1)
      band_totals = bands.flat_map { |band| band_totals(band_rng, band, min, max) }
      fill = band_totals.each_with_index.map do |total, k|
        build(band_rng, total, count + k, real_projects)
      end

      sub_rng = Random.new(seed + 2)
      company_rng = Random.new(seed + 3)
      date_rng = Random.new(seed + 4)
      (density + fill).map do |invoice|
        invoice = with_subscription(sub_rng, invoice, real_projects)
        invoice = with_company_data(company_rng, invoice, real_projects)
        with_date(date_rng, invoice)
      end
    end

    # Employees / revenue from their own random stream (seed + 3), so they never
    # shift totals or Canone: nil while no real project has them, otherwise a
    # real value ±25% (with probability = share of real projects that have it).
    # Deliberately not tied to the invoice size: the page's point is that price
    # does not depend on headcount or revenue.
    def with_company_data(rng, invoice, real_projects)
      invoice.merge(
        employees: plausible_value(rng, real_projects, :employees)&.round,
        revenue: plausible_value(rng, real_projects, :revenue)&.round(-4)
      )
    end

    # A random month within the invoice's year (own stream, seed + 4, so nothing
    # else moves). No company name: plausible invoices have none.
    def with_date(rng, invoice)
      month = rng.rand(1..12)
      invoice.merge(date: format("%04d-%02d", invoice[:year], month), company: nil)
    end

    # Adds the Canone to an invoice: a real subscription share jittered ±20%,
    # capped so Resources + Canone stay within the total.
    def with_subscription(rng, invoice, real_projects)
      shares = real_projects.filter_map { |p| p[:subscription_share] }
      share = shares.empty? ? 0.0 : shares.sample(random: rng) * (1 + rng.rand(-SUBSCRIPTION_JITTER..SUBSCRIPTION_JITTER))
      total = invoice[:total]
      subscription = [ (total * share).round, invoice[:analysis_services] ].min
      invoice.merge(
        subscription: subscription,
        analysis_net: invoice[:analysis_services] - subscription,
        subscription_share: subscription.fdiv(total)
      )
    end

    # One plausible invoice for a given total (index i → id "S<i+1>").
    def build(rng, total, i, real_projects)
      share = rng.rand(SHARE_RANGE)
      resources = (total * share).round
      {
        id: format("S%02d", i + 1),
        year: rng.rand(YEARS),
        resources: resources,
        analysis_services: total - resources,
        total: total,
        resources_share: resources.fdiv(total),
        employees: nil, # filled by with_company_data (own stream)
        revenue: nil
      }.tap { 2.times { rng.rand } } # keeps the historical sequence: totals never move
    end

    # The stratified totals of one fill-in band, clipped strictly inside
    # (min, max) of the real totals and rounded to ROUND_TO.
    def band_totals(rng, band, min, max)
      from = [ band.fetch(:from), min + ROUND_TO ].max
      to = [ band.fetch(:to), max - ROUND_TO ].min
      n = band.fetch(:count).to_i
      return [] if n <= 0 || to <= from

      slot = (to - from).fdiv(n)
      Array.new(n) do |k|
        raw = from + slot * (k + rng.rand)
        ((raw / ROUND_TO).round * ROUND_TO).clamp(from, to)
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
