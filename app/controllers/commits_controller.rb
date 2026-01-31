class CommitsController < ApplicationController
  def index
    @repository = Repository.find(params[:repository_id])
    @commits = @repository.commits.recent
  end

  def sync
    @repository = Repository.find(params[:repository_id])
    CommitSyncJob.perform_later(@repository.id)
    redirect_to repository_commits_path(@repository), notice: "Sync started"
  end
end
