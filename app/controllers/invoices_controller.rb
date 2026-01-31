class InvoicesController < ApplicationController
  def new
    @user = User.first
    @repositories = @user&.repositories || []
  end

  def create
    @user = User.first
    repository_ids = params[:repository_ids] || []
    start_date = params[:start_date].present? ? Date.parse(params[:start_date]) : 30.days.ago
    end_date = params[:end_date].present? ? Date.parse(params[:end_date]) : Date.current

    @commits = Commit
      .joins(:repository)
      .where(repositories: { id: repository_ids, user_id: @user.id })
      .in_date_range(start_date.beginning_of_day, end_date.end_of_day)
      .recent

    @line_items = categorize_commits(@commits)
    @total = @line_items.sum { |item| item[:total] }
    @start_date = start_date
    @end_date = end_date

    render :show
  end

  def show
  end

  private

  def categorize_commits(commits)
    categories = commits.group_by { |c| extract_category(c.message) }

    categories.map do |category, category_commits|
      hours = estimate_hours(category_commits)
      rate = hourly_rate(category)
      {
        category: category,
        description: category_description(category),
        quantity: category_commits.size,
        hours: hours,
        rate: rate,
        total: (hours * rate).round(2)
      }
    end
  end

  def extract_category(message)
    prefix = message.split(":").first.downcase.strip
    case prefix
    when "feat", "feature" then :feature
    when "fix", "bugfix" then :bugfix
    when "docs", "doc" then :documentation
    when "test", "spec" then :testing
    when "refactor" then :refactor
    else :other
    end
  end

  def estimate_hours(commits)
    base_hours = commits.size * 0.5
    complexity_factor = commits.sum { |c| c.message.length > 50 ? 0.25 : 0 }
    (base_hours + complexity_factor).round(1)
  end

  def hourly_rate(category)
    rates = {
      feature: 150.0,
      bugfix: 125.0,
      refactor: 140.0,
      testing: 100.0,
      documentation: 80.0,
      other: 100.0
    }
    rates[category] || 100.0
  end

  def category_description(category)
    descriptions = {
      feature: "New Feature Development",
      bugfix: "Bug Fixes & Issue Resolution",
      refactor: "Code Refactoring",
      testing: "Test Development",
      documentation: "Documentation Updates",
      other: "General Development"
    }
    descriptions[category] || "Development Work"
  end
end
