// Fase 9 — "Range dei progetti": shared types and pure geometry/formatting
// helpers for the range strip. Pure and deterministic (no Intl, no window) so
// the SSR render matches the client render exactly.

export type RangeProject = {
  id: string
  year: number
  resources: number
  analysis_services: number
  total: number
  resources_share: number
  employees: number | null
  revenue: number | null
}

export type ProjectsRangeTexts = {
  intro: string
  legend: { analysis: string; resources: string; resources_hint: string }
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
