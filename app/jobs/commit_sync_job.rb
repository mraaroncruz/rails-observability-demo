class CommitSyncJob < ApplicationJob
  queue_as :default
  include SemanticLogger::Loggable

  def perform(repository_id)
    repository = Repository.find(repository_id)
    service = GithubService.new(repository)

    logger.info(
      "Commit sync started",
      event: "commit_sync_started",
      repository_id: repository.id,
      repository_name: repository.full_name
    )

    commits_data = service.fetch_commits

    commits_data.each do |commit_data|
      repository.commits.find_or_create_by(sha: commit_data[:sha]) do |commit|
        commit.message = commit_data[:message]
        commit.author = commit_data[:author]
        commit.committed_at = commit_data[:committed_at]
      end
    end

    logger.info(
      "Commit sync completed",
      event: "commit_sync_completed",
      repository_id: repository.id,
      commits_synced: commits_data.size
    )
  end
end
