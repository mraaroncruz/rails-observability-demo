class DashboardController < ApplicationController
  def index
    @user = User.first
    @repositories = @user&.repositories&.includes(:commits) || []
    @recent_commits = @user&.commits&.recent&.limit(20) || []
  end
end
