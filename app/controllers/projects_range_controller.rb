# frozen_string_literal: true

# Fase 9 — "Range dei progetti": an internal, auth-gated page (independent of the
# presale call flow) that plots every concluded Bravo project, anonymised, on a
# linear strip. Data comes from content/config/projects-range.json via
# ContentConfig.projects_range; nothing is persisted.
class ProjectsRangeController < ApplicationController
  def show
    render inertia: "ProjectsRange", props: ContentConfig.projects_range
  end
end
