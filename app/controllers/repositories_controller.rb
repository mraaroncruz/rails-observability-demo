class RepositoriesController < ApplicationController
  def sync_all
    user = User.first
    user.repositories.each do |repo|
      CommitSyncJob.perform_later(repo.id)
    end
    redirect_to root_path, notice: "Syncing #{user.repositories.count} repositories..."
  end
end
