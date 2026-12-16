require "test_helper"
require "minitest/mock"

class ContentConfigTest < ActiveSupport::TestCase
  test "all config files load without raising" do
    assert_nothing_raised do
      ContentConfig.segments
      ContentConfig.decision_tree
      ContentConfig.criticalities
      ContentConfig.mappings
      ContentConfig.slides
    end
  end

  test "there are seven segments" do
    assert_equal 7, ContentConfig.segments.size
    assert(ContentConfig.segments.all? { |s| s[:id].present? && s[:label].present? })
  end

  test "there are thirteen criticalities with ids 1..13" do
    criticalities = ContentConfig.criticalities
    assert_equal 13, criticalities.size
    assert_equal (1..13).to_a, criticalities.map { |c| c[:id] }.sort
  end

  test "the decision tree has a valid start node" do
    tree = ContentConfig.decision_tree
    assert tree[:start].present?
    assert tree[:questions].key?(tree[:start].to_sym)
  end

  test "every mapping references a known segment and known criticalities" do
    segment_ids = ContentConfig.segments.map { |s| s[:id] }
    criticality_ids = ContentConfig.criticalities.map { |c| c[:id] }

    ContentConfig.mappings.each do |mapping|
      assert_includes segment_ids, mapping[:segment]
      assert mapping[:operationalProfile].present?
      mapping[:criticalities].each do |id|
        assert_includes criticality_ids, id
      end
    end
  end

  test "criticalities_for_segment resolves a known segment to its subset" do
    resolved = ContentConfig.criticalities_for_segment(segment: "meccanica")

    assert_equal [ 1, 2, 3, 4, 7, 8, 10 ], resolved.map { |c| c[:id] }
    assert(resolved.all? { |c| c[:label].present? })
  end

  test "criticalities_for_segment unions the segment's mappings, deduped and in canonical order" do
    # imballaggi-e-packaging declares its ids out of order (… 6, 5, 7) across
    # mappings; the union normalises to canonical (id-ascending) order with no dupes.
    resolved = ContentConfig.criticalities_for_segment(segment: "imballaggi-e-packaging")

    assert_equal [ 1, 2, 3, 4, 5, 6, 7 ], resolved.map { |c| c[:id] }
  end

  test "operational_profiles enumerates every decision-tree leaf path" do
    profiles = ContentConfig.operational_profiles

    assert_equal 18, profiles.size
    assert_equal profiles.size, profiles.uniq.size
    assert_includes profiles, "ho-excel-bom-bom1"
    assert_includes profiles, "mixed-noiot-mrp-nobom"
    # every enumerated profile decodes cleanly back through the tree
    assert(profiles.all? { |p| ContentConfig.decode_profile(p).any? })
  end

  test "the questionnaire loads with groups and each group has items" do
    questionnaire = ContentConfig.questionnaire
    groups = questionnaire[:groups]
    assert groups.present?
    assert(groups.all? { |g| g[:title].present? && g[:items].present? })
  end

  test "every questionnaire group declares a phase of 1 or 2" do
    groups = ContentConfig.questionnaire[:groups]
    assert(groups.all? { |g| [ 1, 2 ].include?(g[:phase]) }, "every group needs phase: 1 or 2")
  end

  test "the questionnaire groups match the Fase 6 split (title + phase, in order)" do
    expected = [
      [ "Interlocutore", 1 ],
      [ "Produzione & macchine", 1 ],
      [ "Gestione & software", 1 ],
      [ "Terziarizzazione", 1 ],
      [ "Criticità attuali", 1 ],
      [ "Miglioramenti desiderati", 1 ],
      [ "Azienda", 2 ]
    ]
    actual = ContentConfig.questionnaire[:groups].map { |g| [ g[:title], g[:phase] ] }
    assert_equal expected, actual
  end

  test "Terziarizzazione holds exactly the conto-terzi/outsourcing fields, with the same visible_if as before" do
    group = ContentConfig.questionnaire[:groups].find { |g| g[:title] == "Terziarizzazione" }
    assert group, "Terziarizzazione group is missing"

    fields = group[:items].map { |i| i[:field] }
    assert_equal %w[ does_subcontract_manufacturing subcontract_turnover_percentage does_outsource_work ], fields

    percentage = group[:items].find { |i| i[:field] == "subcontract_turnover_percentage" }
    assert_equal({ field: "does_subcontract_manufacturing", equals: true }, percentage[:visible_if])
  end

  test "Azienda (phase 2) holds exactly the six residual company fields" do
    group = ContentConfig.questionnaire[:groups].find { |g| g[:title] == "Azienda" }
    assert_equal 2, group[:phase]

    fields = group[:items].map { |i| i[:field] }
    assert_equal %w[
      production_operators_count
      technical_office_people_count
      administrative_people_count
      other_office_people_count
      total_people_count
      annual_turnover_amount
    ], fields
  end

  test "the three cut groups (Motivazione, Obiettivi, Aspettative) no longer exist" do
    titles = ContentConfig.questionnaire[:groups].map { |g| g[:title] }
    assert_not_includes titles, "Motivazione del contatto"
    assert_not_includes titles, "Obiettivi di business"
    assert_not_includes titles, "Aspettative"

    keys = ContentConfig.questionnaire_field_keys[:scalar] + ContentConfig.questionnaire_field_keys[:multi_select]
    %i[
      contact_reason_categories contact_reason_other_text
      business_goal_categories business_goal_other_text
      mes_expectations_text
    ].each { |field| assert_not_includes keys, field }
  end

  test "questionnaire(phase:) filters groups, and questionnaire_field_keys ignores phase entirely" do
    phase1_titles = ContentConfig.questionnaire(phase: 1)[:groups].map { |g| g[:title] }
    assert_equal [
      "Interlocutore", "Produzione & macchine", "Gestione & software",
      "Terziarizzazione", "Criticità attuali", "Miglioramenti desiderati"
    ], phase1_titles

    assert_equal [ "Azienda" ], ContentConfig.questionnaire(phase: 2)[:groups].map { |g| g[:title] }

    # /update must keep permitting fields from both phases regardless of which
    # screen wrote them — questionnaire_field_keys must not filter by phase.
    keys = ContentConfig.questionnaire_field_keys[:scalar]
    assert_includes keys, :does_subcontract_manufacturing # phase 1
    assert_includes keys, :annual_turnover_amount # phase 2
  end

  test "every questionnaire ref points to a real decision-tree question, each referenced once" do
    tree = ContentConfig.decision_tree
    refs = ContentConfig.questionnaire[:groups]
      .flat_map { |g| g[:items] }
      .filter_map { |i| i[:ref] }

    refs.each { |ref| assert tree[:questions].key?(ref.to_sym), "unknown ref #{ref}" }
    assert_equal tree[:questions].keys.map(&:to_s).sort, refs.sort,
      "every decision-tree question must be referenced exactly once"
  end

  test "questionnaire inline field keys are unique and multi_select fields have options" do
    fields = ContentConfig.questionnaire[:groups]
      .flat_map { |g| g[:items] }
      .select { |i| i[:field].present? }

    keys = fields.map { |f| f[:field] }
    assert_equal keys.uniq, keys, "duplicate field keys"

    fields.select { |f| f[:type] == "multi_select" }.each do |f|
      assert f[:options].present?, "multi_select #{f[:field]} needs options"
    end
  end

  test "total_people_count declares an autosum over the four count fields" do
    total = ContentConfig.questionnaire[:groups]
      .flat_map { |g| g[:items] }
      .find { |i| i[:field] == "total_people_count" }

    assert total, "total_people_count field is missing"
    assert_equal(
      %w[
        production_operators_count
        technical_office_people_count
        administrative_people_count
        other_office_people_count
      ],
      total[:autosum],
    )
  end

  test "every questionnaire visible_if references a real field or decision-tree ref" do
    tree = ContentConfig.decision_tree
    fields = ContentConfig.questionnaire[:groups].flat_map { |g| g[:items] }
    known = fields.filter_map { |i| i[:field] }

    fields.filter_map { |i| i[:visible_if] }.each do |cond|
      if cond[:ref]
        assert tree[:questions].key?(cond[:ref].to_sym), "visible_if ref #{cond[:ref]} unknown"
        answer_codes = tree.dig(:questions, cond[:ref].to_sym, :answers).map { |a| a[:code] }
        assert_includes answer_codes, cond[:equals], "visible_if ref value #{cond[:equals]} is not an answer of #{cond[:ref]}"
      else
        assert_includes known, cond[:field], "visible_if points to unknown field #{cond[:field]}"
      end
      assert(cond.key?(:includes) || cond.key?(:equals), "visible_if needs includes or equals")
    end
  end

  test "the software-name field is gated on the decision-tree d3=mrp answer" do
    software = ContentConfig.questionnaire[:groups]
      .flat_map { |g| g[:items] }
      .find { |i| i[:field] == "production_management_software_name" }

    assert software
    assert_equal({ ref: "d3", equals: "mrp" }, software[:visible_if])
  end

  test "questionnaire_field_keys splits multi_select from scalar and excludes refs" do
    keys = ContentConfig.questionnaire_field_keys

    assert_includes keys[:multi_select], :contact_roles
    assert_includes keys[:scalar], :annual_turnover_amount
    assert_includes keys[:scalar], :does_subcontract_manufacturing
    # refs (decision-tree questions) are not stored as qualification fields
    refute_includes keys[:scalar], :d1
    refute_includes keys[:multi_select], :d1
    assert (keys[:multi_select] & keys[:scalar]).empty?
  end

  test "mappings cover every segment x operational profile and every segment resolves a non-empty subset" do
    segment_ids = ContentConfig.segments.map { |s| s[:id] }
    profiles = ContentConfig.operational_profiles

    # Data-integrity invariant: a row for each (segment, profile) combination, each
    # with at least one criticality.
    assert_equal segment_ids.size * profiles.size, ContentConfig.mappings.size
    assert(ContentConfig.mappings.all? { |m| m[:criticalities].any? })

    # Every known segment resolves to a non-empty per-segment subset.
    segment_ids.each do |segment|
      assert ContentConfig.criticalities_for_segment(segment: segment).any?,
        "no criticalities for segment #{segment}"
    end
  end

  test "criticalities_for_segment returns [] for an unknown or blank segment (fallback)" do
    assert_equal [], ContentConfig.criticalities_for_segment(segment: "does-not-exist")
    assert_equal [], ContentConfig.criticalities_for_segment(segment: nil)
    assert_equal [], ContentConfig.criticalities_for_segment(segment: "")
  end

  test "decode_profile walks the tree into readable question/answer steps" do
    steps = ContentConfig.decode_profile("ho-excel-bom-bom1")

    assert_equal 4, steps.size
    assert_equal "La produzione è Human Only?", steps.first[:question]
    assert_equal "Sì", steps.first[:answer]
    assert_equal "Multilivello", ContentConfig.decode_profile("ho-excel-bom-bomN").last[:answer]
  end

  test "decode_profile handles a skipped-question path (d1=Sì skips d2)" do
    steps = ContentConfig.decode_profile("mixed-noiot-excel-nobom")

    # mixed -> d2 asked -> noiot -> excel -> nobom (d5 skipped)
    assert_equal %w[ d1 d2 d3 d4 ].size, steps.size
    assert_equal "No", steps.last[:answer]
  end

  test "decode_profile returns [] for a blank profile" do
    assert_equal [], ContentConfig.decode_profile(nil)
    assert_equal [], ContentConfig.decode_profile("")
  end

  # The shared `criticalities/` folder is the fallback baseline (segment: nil
  # exercises it directly, without coupling to per-segment art).
  test "steps_for discovers the step/phase structure from the shared bitmaps" do
    steps = ContentConfig.steps_for(
      criticality_id: 1,
      segment: nil,
      operational_profile: "ho-excel-bom-bom1"
    )

    assert_equal %w[ C01-step1 C01-step2 C01-step3 C01-step4 ], steps.map { |s| s[:id] }
    # step3 has two phases (C01-step3.f1 / .f2)
    assert_equal 2, steps.find { |s| s[:id] == "C01-step3" }[:phases].size
    assert_equal({ kind: "image", audio: false }, steps.first[:phases].first.slice(:kind, :audio))
    assert_equal "/presentation_assets/criticalities/C01-step1.png", path_of(steps.first[:phases].first)
    # title/body come from slides.json (carried over)
    assert_equal "Tempi disponibili da subito.", steps.first[:title]
  end

  test "steps_for applies a token override when the profile contains the token" do
    with_assets("criticalities/C92-step1.png", "criticalities/C92-step1-bomN.png") do
      assert(seg_step1_url(92, segment: nil, profile: "ho-excel-bom-bom1").end_with?("C92-step1.png"))
      assert(seg_step1_url(92, segment: nil, profile: "ho-excel-bom-bomN").end_with?("C92-step1-bomN.png"))
    end
  end

  test "intro_steps resolves the shared intro flow with texts from intro.json" do
    steps = ContentConfig.intro_steps

    assert_equal %w[ Intro-step1 Intro-step2 Intro-step3 ], steps.map { |s| s[:id] }
    assert_equal "/presentation_assets/intro/Intro-step1.png", path_of(steps.first[:phases].first)
    # titles/body come from intro.json (text-per-step) — assert against the file so
    # editing the intro copy doesn't break this wiring test.
    intro_json = JSON.parse(Rails.root.join("content/config/intro.json").read)
    assert_equal intro_json["steps"].first["title"], steps.first[:title]
  end

  test "parse_asset_name accepts the Intro code without breaking criticalities" do
    intro = ContentConfig.send(:parse_asset_name, "Intro-step2.png")
    assert_equal "Intro", intro[:code]
    assert_equal 2, intro[:step]
    assert_nil intro[:token]

    crit = ContentConfig.send(:parse_asset_name, "C01-step3.f2.png")
    assert_equal "C01", crit[:code]
    assert_equal 3, crit[:step]
    assert_equal 2, crit[:phase]
  end

  test "video_url_for reads videos.json: a configured url resolves, an unknown criticality is nil" do
    # Content-agnostic (the actual URLs are content and will change): criticality
    # 1 is configured, so it resolves; criticality 999 does not exist.
    assert ContentConfig.video_url_for(
      criticality_id: 1, segment: "meccanica", operational_profile: "ho-excel-bom-bom1"
    ).present?
    assert_nil ContentConfig.video_url_for(
      criticality_id: 999, segment: nil, operational_profile: nil
    )
  end

  test "video_url_for precedence: segment+token > token > segment > base" do
    fixture = [ {
      id: 50,
      url: "BASE",
      tokens: { bomN: "SHARED-TOKEN" },
      segments: { meccanica: { url: "SEG", tokens: { bomN: "SEG-TOKEN" } } }
    } ]
    ContentConfig.stub :videos, fixture do
      # segment+token override is the most specific
      assert_equal "SEG-TOKEN", ContentConfig.video_url_for(
        criticality_id: 50, segment: "meccanica", operational_profile: "ho-excel-bom-bomN"
      )
      # a segment with no entry falls through to the shared token override
      assert_equal "SHARED-TOKEN", ContentConfig.video_url_for(
        criticality_id: 50, segment: "elettronica", operational_profile: "ho-excel-bom-bomN"
      )
      # no matching token → the segment default beats the base
      assert_equal "SEG", ContentConfig.video_url_for(
        criticality_id: 50, segment: "meccanica", operational_profile: "ho-excel-bom-bom1"
      )
      # no segment, no matching token → the shared base
      assert_equal "BASE", ContentConfig.video_url_for(
        criticality_id: 50, segment: nil, operational_profile: "ho-excel-bom-bom1"
      )
    end
  end

  test "steps_for returns [] for a criticality with no bitmaps" do
    assert_equal [], ContentConfig.steps_for(
      criticality_id: 90, segment: "meccanica", operational_profile: "ho-excel-bom-bom1"
    )
  end

  # The tests below use fictitious criticalities (C97/C98/C99) so they create and
  # remove their own fixtures without ever touching the real per-segment art. Each
  # test owns a distinct code so they don't collide on disk when the suite runs in
  # parallel processes.

  test "steps_for takes the step/phase structure from the segment folder, shared as fallback" do
    with_assets(
      "criticalities/C97-step1.png", "criticalities/C97-step2.png",
      "meccanica/C97-step1.png", "meccanica/C97-step2.png", "meccanica/C97-step3.png"
    ) do
      meccanica = ContentConfig.steps_for(
        criticality_id: 97, segment: "meccanica", operational_profile: "ho-excel-bom-bom1"
      )
      elettronica = ContentConfig.steps_for(
        criticality_id: 97, segment: "elettronica", operational_profile: "ho-excel-bom-bom1"
      )

      # meccanica authors its own flow (3 steps)
      assert_equal %w[ C97-step1 C97-step2 C97-step3 ], meccanica.map { |s| s[:id] }
      # a segment with no C97 art falls back to the shared structure (2 steps)
      assert_equal %w[ C97-step1 C97-step2 ], elettronica.map { |s| s[:id] }
    end
  end

  test "steps_for resolves the segment image and falls back to shared for other segments" do
    with_assets("criticalities/C98-step1.png", "meccanica/C98-step1.png") do
      assert(seg_step1_url(98, segment: "meccanica").end_with?("meccanica/C98-step1.png"))
      assert(seg_step1_url(98, segment: "elettronica").end_with?("criticalities/C98-step1.png"))
    end
  end

  test "steps_for precedence: segment+token > shared token > segment default > shared default" do
    # segment+token beats the shared token
    with_assets(
      "criticalities/C99-step1.png", "criticalities/C99-step1-bomN.png",
      "meccanica/C99-step1.png", "meccanica/C99-step1-bomN.png"
    ) do
      assert(seg_step1_url(99, segment: "meccanica", profile: "ho-excel-bom-bomN")
        .end_with?("meccanica/C99-step1-bomN.png"))
    end

    # without a segment token file, the shared token beats the segment default;
    # with no matching token, the segment default beats the shared default
    with_assets(
      "criticalities/C99-step1.png", "criticalities/C99-step1-bomN.png",
      "meccanica/C99-step1.png"
    ) do
      assert(seg_step1_url(99, segment: "meccanica", profile: "ho-excel-bom-bomN")
        .end_with?("criticalities/C99-step1-bomN.png"))
      assert(seg_step1_url(99, segment: "meccanica", profile: "ho-excel-bom-bom1")
        .end_with?("meccanica/C99-step1.png"))
    end
  end

  # --- M19: minivideos as steps or phases --------------------------------------
  # Fixture codes C93–C96 are owned one per test (see the C97–C99 note above).

  test "parse_asset_name recognises .mp4 and the .audio suffix" do
    video = ContentConfig.send(:parse_asset_name, "C03-step2.mp4")
    assert_equal({ code: "C03", step: 2, token: nil, phase: nil, kind: "video", audio: false }, video)

    spoken = ContentConfig.send(:parse_asset_name, "C03-step2.audio.mp4")
    assert_equal [ "video", true, nil ], spoken.values_at(:kind, :audio, :token)

    full = ContentConfig.send(:parse_asset_name, "C03-step2-bomN.f2.audio.mp4")
    assert_equal [ "bomN", 2, true ], full.values_at(:token, :phase, :audio)

    image = ContentConfig.send(:parse_asset_name, "C03-step2.png")
    assert_equal [ "image", false ], image.values_at(:kind, :audio)
  end

  test "parse_asset_name reads a hyphenated -audio as a token and rejects other names" do
    # -audio with a hyphen is a (never-matching) token, not the audio flag
    hyphen = ContentConfig.send(:parse_asset_name, "C03-step2-audio.mp4")
    assert_equal [ "audio", false ], hyphen.values_at(:token, :audio)

    assert_nil ContentConfig.send(:parse_asset_name, "C03-step2.audio.png") # .audio is mp4-only
    assert_nil ContentConfig.send(:parse_asset_name, "C04-step3.mov") # source videos are ignored
    assert_nil ContentConfig.send(:parse_asset_name, "C03-step2.webm")
  end

  test "steps_for counts videos in the structure, including mixed image/video phases" do
    with_assets(
      "criticalities/C96-step1.mp4",
      "criticalities/C96-step2.f1.png", "criticalities/C96-step2.f2.mp4",
      "criticalities/C96-step3-bomN.mp4" # token variants never add structure
    ) do
      steps = ContentConfig.steps_for(criticality_id: 96, segment: nil, operational_profile: "ho-excel-bom-bom1")

      assert_equal %w[ C96-step1 C96-step2 ], steps.map { |s| s[:id] }
      assert_equal [ "video" ], steps[0][:phases].map { |p| p[:kind] }
      assert_equal %w[ image video ], steps[1][:phases].map { |p| p[:kind] }
      assert(path_of(steps[1][:phases][1]).end_with?("criticalities/C96-step2.f2.mp4"))
    end
  end

  test "steps_for prefers .audio.mp4 over .mp4 over .png for the same logical name" do
    with_assets("criticalities/C95-step1.png", "criticalities/C95-step1.mp4", "criticalities/C95-step1.audio.mp4") do
      phase = ContentConfig.steps_for(criticality_id: 95, segment: nil, operational_profile: "")[0][:phases][0]
      assert(path_of(phase).end_with?("C95-step1.audio.mp4"))
      assert_equal [ "video", true ], phase.values_at(:kind, :audio)
    end

    with_assets("criticalities/C95-step1.png", "criticalities/C95-step1.mp4") do
      phase = ContentConfig.steps_for(criticality_id: 95, segment: nil, operational_profile: "")[0][:phases][0]
      assert(path_of(phase).end_with?("C95-step1.mp4"))
      assert_equal [ "video", false ], phase.values_at(:kind, :audio)
    end
  end

  test "the resolution chain still beats the extension priority" do
    with_assets(
      "criticalities/C94-step1.mp4", "criticalities/C94-step1-bomN.audio.mp4",
      "meccanica/C94-step1.png", "meccanica/C94-step1-bomN.png"
    ) do
      # segment+token (a png) beats the shared token (a spoken video)
      assert(seg_step1_url(94, segment: "meccanica", profile: "ho-excel-bom-bomN")
        .end_with?("meccanica/C94-step1-bomN.png"))
      # segment default (a png) beats the shared default (a video)
      assert(seg_step1_url(94, segment: "meccanica", profile: "ho-excel-bom-bom1")
        .end_with?("meccanica/C94-step1.png"))
      # no segment art: the shared token video wins
      assert(seg_step1_url(94, segment: "elettronica", profile: "ho-excel-bom-bomN")
        .end_with?("criticalities/C94-step1-bomN.audio.mp4"))
    end
  end

  test "phase URLs carry a ?v=<mtime> version that changes when the file is re-exported" do
    with_assets("criticalities/C93-step1.mp4") do
      file = Rails.root.join("content/assets/criticalities/C93-step1.mp4")
      File.utime(Time.at(1_700_000_000), Time.at(1_700_000_000), file)
      url = ContentConfig.steps_for(criticality_id: 93, segment: nil, operational_profile: "")[0][:phases][0][:url]
      assert_equal "/presentation_assets/criticalities/C93-step1.mp4?v=1700000000", url

      File.utime(Time.at(1_700_000_500), Time.at(1_700_000_500), file)
      url = ContentConfig.steps_for(criticality_id: 93, segment: nil, operational_profile: "")[0][:phases][0][:url]
      assert(url.end_with?("?v=1700000500"))
    end
  end

  test "projects_range exposes the 16 anonymised projects with computed total and Resources share" do
    data = ContentConfig.projects_range
    projects = data[:projects]

    assert_equal 16, projects.size
    assert_equal (1..16).map { |n| format("P%02d", n) }, projects.map { |p| p[:id] }
    projects.each do |p|
      assert_in_delta p[:resources] + p[:analysis_services], p[:total], 0.001
      assert_in_delta p[:resources].fdiv(p[:total]), p[:resources_share], 0.0001
      assert_includes 2022..2026, p[:year]
    end

    projects.each do |p|
      assert_operator p[:subscription], :>, 0
      assert_in_delta p[:analysis_services] - p[:subscription], p[:analysis_net], 0.001
      assert_in_delta p[:subscription].fdiv(p[:total]), p[:subscription_share], 0.0001
    end
    assert_equal 15, projects.count { |p| p[:employees] }
    assert(projects.all? { |p| p[:revenue] })

    projects.each do |p|
      assert_match(/\A\d{4}-\d{2}\z/, p[:date])
      assert_equal p[:year], p[:date][0, 4].to_i
      assert p[:company].present?
    end
    assert_match(/\A\d{4}-\d{2}\z/, data[:today])

    p07 = projects.find { |p| p[:id] == "P07" }
    assert_equal "2024-02", p07[:date]
    assert_equal "VED SRL", p07[:company]
    assert_equal 240, p07[:employees]
    assert_equal 28_364_427, p07[:revenue]
    assert_equal 5000, p07[:subscription]
    assert_equal 25_612, p07[:analysis_net]
    assert_equal 1575, projects.find { |p| p[:id] == "P15" }[:subscription]

    p15 = projects.find { |p| p[:id] == "P15" }
    assert_in_delta 9959.38, p15[:total], 0.001

    totals = projects.map { |p| p[:total] }
    assert_equal 9000, totals.min
    assert_equal 90420, totals.max

    assert data[:texts][:intro].start_with?("Ogni barra è un progetto Bravo concluso.")
    assert_equal "Analisi e Servizi", data[:texts][:legend][:analysis]
    assert_equal "Risorse", data[:texts][:legend][:resources]
    assert_equal "Canone", data[:texts][:legend][:subscription]
  end

  test "projects-range.json stores no totals and no excluded fields (notes, licences, sale type)" do
    raw = JSON.parse(Rails.root.join("content/config/projects-range.json").read)
    allowed = %w[id year date company resources analysis_services subscription employees revenue]
    raw["projects"].each do |p|
      assert_equal allowed.sort, p.keys.sort, "unexpected keys in #{p["id"]}"
      assert_match(/\AP\d{2}\z/, p["id"])
    end
  end

  private
    def seg_step1_url(criticality_id, segment:, profile: "ho-excel-bom-bom1")
      steps = ContentConfig.steps_for(
        criticality_id: criticality_id, segment: segment, operational_profile: profile
      )
      step_id = format("C%02d-step1", criticality_id)
      phase = steps.find { |s| s[:id] == step_id }&.dig(:phases)&.first
      phase && path_of(phase)
    end

    # The served URL of a phase without its ?v=<mtime> cache-busting version.
    def path_of(phase)
      phase[:url].split("?").first
    end

    # Creates tiny PNG fixtures under content/assets/ for the duration of the
    # block, then removes them. Lets the file-driven resolver be exercised
    # without committing art to the repo. Use only filenames (e.g. C99-*) that
    # do not collide with real bitmaps, since the fixtures are deleted on exit.
    def with_assets(*relative_paths)
      paths = relative_paths.map { |rp| Rails.root.join("content", "assets", rp) }
      paths.each do |path|
        FileUtils.mkdir_p(path.dirname)
        File.binwrite(path, "")
      end
      yield
    ensure
      paths&.each { |path| FileUtils.rm_f(path) }
    end
end
