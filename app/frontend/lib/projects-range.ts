// Fase 9 — "Range dei progetti": shared types and pure geometry/formatting
// helpers for the range strip. Pure and deterministic (no Intl, no window) so
// the SSR render matches the client render exactly.

export type RangeProject = {
  id: string
  year: number
  resources: number
  analysis_services: number // incl. the Canone (Excel: Macro + Canone + Servizi)
  subscription: number // the Canone
  analysis_net: number // analysis_services without the Canone
  date: string // "YYYY-MM"
  company: string | null // null on plausible invoices
  total: number
  resources_share: number
  subscription_share: number
  employees: number | null
  revenue: number | null
}

export type ProjectsRangeTexts = {
  intro: string
  legend: {
    analysis: string
    resources: string
    subscription: string
    resources_hint: string
  }
}

export type Range = { min: number; max: number }

// Horizontal padding (in % of the strip width) kept free at each side, so the
// extreme bars don't sit on the strip's edge.
export const STRIP_PADDING_PCT = 4

export function rangeOf(projects: RangeProject[]): Range {
  if (projects.length === 0) return { min: 0, max: 0 }
  const totals = projects.map((p) => p.total)
  return { min: Math.min(...totals), max: Math.max(...totals) }
}

// Linear position of a total on the strip, in % of its width.
export function xPercent(total: number, range: Range): number {
  const span = range.max - range.min
  const usable = 100 - 2 * STRIP_PADDING_PCT
  if (span <= 0) return 50
  return STRIP_PADDING_PCT + ((total - range.min) / span) * usable
}

// "€ 9.000" — rounded to the euro, "." as thousands separator.
export function formatEuro(value: number): string {
  const rounded = Math.round(value)
  const sign = rounded < 0 ? "-" : ""
  const digits = String(Math.abs(rounded)).replace(/\B(?=(\d{3})+(?!\d))/g, ".")
  return `€ ${sign}${digits}`
}

// Shown in the tooltip wherever a value is missing.
export const NOT_AVAILABLE = "n.d."

// Compact amount for revenue: "3,5M", "850k", "900". Deterministic (no Intl).
export function formatCompact(value: number): string {
  const abs = Math.abs(value)
  const fmt = (n: number) => {
    const s = n.toFixed(1).replace(/\.0$/, "")
    return s.replace(".", ",")
  }
  if (abs >= 1_000_000_000) return `${fmt(value / 1_000_000_000)}G`
  if (abs >= 1_000_000) return `${fmt(value / 1_000_000)}M`
  if (abs >= 1_000) return `${fmt(value / 1_000)}k`
  return String(Math.round(value))
}

// The project whose bar is closest to a horizontal pixel offset on the strip,
// or null when none is within maxDistancePx. Used by the hover handler, so
// overlapping bars stay reachable without per-bar hit areas.
export function nearestProject<T extends { total: number }>(
  xPx: number,
  widthPx: number,
  projects: T[],
  range: Range,
  maxDistancePx = 12,
): T | null {
  let best: T | null = null
  let bestDistance = Infinity
  for (const p of projects) {
    const distance = Math.abs((xPercent(p.total, range) / 100) * widthPx - xPx)
    if (distance < bestDistance) {
      best = p
      bestDistance = distance
    }
  }
  return bestDistance <= maxDistancePx ? best : null
}

// --- Dates ---------------------------------------------------------------

const MONTHS = ["gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"]

// "2024-02" → months since year 0 (2024 * 12 + 1).
export function monthIndex(yyyyMm: string): number {
  const [y, m] = yyyyMm.split("-").map(Number)
  return y * 12 + (m - 1)
}

// Months-since-year-0 → "feb 2024".
export function formatMonth(index: number): string {
  return `${MONTHS[((index % 12) + 12) % 12]} ${Math.floor(index / 12)}`
}

// The month shown for each invoice. With no window (null/0) it is the real
// one. With a window of X months, every invoice's age (today − date) is scaled
// proportionally so the oldest of `all` falls X months ago: the relative order
// and the interleaving of dates stay as they are, but nothing goes back more
// than X months. `all` should be every invoice (real + plausible), so the
// mapping does not change when the plausible toggle does.
export function displayMonths(
  all: { id: string; date: string }[],
  today: string,
  windowMonths: number | null,
): Map<string, number> {
  const now = monthIndex(today)
  const ages = all.map((p) => [p.id, Math.max(0, now - monthIndex(p.date))] as const)
  if (!windowMonths || windowMonths <= 0) {
    return new Map(ages.map(([id, age]) => [id, now - age]))
  }
  const maxAge = Math.max(1, ...ages.map(([, age]) => age))
  return new Map(
    ages.map(([id, age]) => [id, now - Math.round((age * windowMonths) / maxAge)]),
  )
}
