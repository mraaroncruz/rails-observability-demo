puts "Creating demo user..."

user = User.find_or_create_by!(github_id: 12345) do |u|
  u.github_username = "demo_developer"
  u.name = "Demo Developer"
  u.email = "demo@example.com"
  u.id = 847
end

puts "Creating repositories..."

repos_data = [
  { github_id: 100001, name: "billing-api", full_name: "demo_developer/billing-api" },
  { github_id: 100002, name: "frontend-app", full_name: "demo_developer/frontend-app" },
  { github_id: 100003, name: "data-pipeline", full_name: "demo_developer/data-pipeline" }
]

repos = repos_data.map do |repo_data|
  user.repositories.find_or_create_by!(github_id: repo_data[:github_id]) do |r|
    r.name = repo_data[:name]
    r.full_name = repo_data[:full_name]
  end
end

puts "Creating commits..."

commit_templates = [
  { prefix: "feat", messages: [
    "add user authentication flow",
    "implement invoice PDF generation",
    "add webhook support for GitHub events",
    "implement commit categorization algorithm",
    "add client management dashboard"
  ] },
  { prefix: "fix", messages: [
    "resolve timeout in payment processing",
    "handle edge case in date parsing",
    "correct timezone handling in reports",
    "fix email notification delivery",
    "resolve API rate limiting issue"
  ] },
  { prefix: "docs", messages: [
    "update API documentation",
    "add README installation guide",
    "document environment variables"
  ] },
  { prefix: "refactor", messages: [
    "extract billing service from controller",
    "reorganize folder structure",
    "improve error handling in sync job"
  ] },
  { prefix: "test", messages: [
    "add integration tests for invoice generation",
    "add unit tests for commit parser"
  ] },
  { prefix: "chore", messages: [
    "update dependencies",
    "configure CI pipeline",
    "add Docker support"
  ] }
]

repos.each do |repo|
  next if repo.commits.any?

  base_time = 2.days.ago
  commit_count = 0

  commit_templates.each do |template|
    template[:messages].sample(rand(1..3)).each do |message|
      repo.commits.create!(
        sha: SecureRandom.hex(20),
        message: "#{template[:prefix]}: #{message}",
        author: user.name,
        committed_at: base_time - commit_count.hours - rand(0..30).minutes
      )
      commit_count += rand(1..4)
    end
  end
end

total_commits = Commit.count
puts "Created #{user.repositories.count} repositories with #{total_commits} commits"
puts "Done! Visit http://localhost:3000 to see the demo."
