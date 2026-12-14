# frozen_string_literal: true

require "test_helper"

class ProjectsRangeControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
  end

  test "unauthenticated users are redirected to login" do
    get projects_range_path
    assert_redirected_to login_path
  end

  test "authenticated users see the range page with the 16 projects" do
    post login_path, params: { email: @user.email, password: "password" }
    get projects_range_path
    assert_response :success

    page = inertia_page
    assert_equal "ProjectsRange", page["component"]
    projects = page.dig("props", "projects")
    assert_equal 16, projects.size
    assert_equal 90420, projects.find { |p| p["id"] == "P02" }["total"]
    assert page.dig("props", "texts", "intro").present?
    assert_equal 24, page.dig("props", "plausible_projects").size
  end

  private
    # The Inertia page object embedded in the initial HTML response.
    def inertia_page
      node = Nokogiri::HTML(response.body).at_css("[data-page]")
      if node
        JSON.parse(node["data-page"])
      else
        json = Nokogiri::HTML(response.body).at_css("script[data-page]")
        JSON.parse(json.text)
      end
    end
end
