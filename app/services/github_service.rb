class GithubService
  include SemanticLogger::Loggable

  CACHE_TTL = 4.hours
  CACHE_KEY_PREFIX = "github:commits"

  class NotModified < StandardError; end

  def initialize(repository)
    @repository = repository
    @user = repository.user
    @tracer = OpenTelemetry.tracer_provider.tracer("github_service") if tracing_enabled?
  end

  def fetch_commits
    with_span("github_service.fetch_commits", repository: @repository.full_name) do |span|
      cache_key = "#{CACHE_KEY_PREFIX}:#{@repository.id}"
      cached_data = Rails.cache.read(cache_key)

      if cached_data && cache_still_valid?(cached_data)
        span&.set_attribute("cache.hit", true)
        span&.set_attribute("cache.age_hours", calculate_cache_age_hours(cached_data))
        record_cache_hit(cached_data)
        return cached_data[:commits]
      end

      span&.set_attribute("cache.hit", false)
      fresh_commits = fetch_from_github(cached_data&.dig(:etag))
      store_in_cache(cache_key, fresh_commits)
      fresh_commits
    rescue NotModified
      span&.set_attribute("cache.hit", true)
      span&.set_attribute("cache.validated_with_api", true)
      span&.set_attribute("cache.age_hours", calculate_cache_age_hours(cached_data))
      record_cache_hit(cached_data, validated: true)
      cached_data[:commits]
    end
  end

  private

  def cache_still_valid?(cached_data)
    return false unless cached_data
    return false if force_refresh?

    cached_at = cached_data[:cached_at]
    cache_age = Time.current - cached_at

    if stale_cache_mode?
      # In stale cache mode, ~20% of requests still "revalidate" with GitHub
      # This lets us show the 304 Not Modified behavior in traces
      rand > 0.2  # 80% cache hit, 20% revalidate
    else
      cache_age < CACHE_TTL
    end
  end

  def fetch_from_github(etag = nil)
    record_cache_miss
    start_time = Time.current

    result = if mock_mode?
      simulate_github_response(etag)
    else
      real_github_request(etag)
    end

    duration = Time.current - start_time
    record_api_call(status: 200, duration: duration)
    result
  rescue NotModified
    duration = Time.current - start_time
    record_api_call(status: 304, duration: duration)
    raise
  end

  def simulate_github_response(etag)
    simulate_latency

    if stale_cache_mode? && etag.present?
      raise NotModified
    end

    generate_mock_commits
  end

  def generate_mock_commits
    base_time = Time.current
    commit_messages = [
      "feat: add user authentication",
      "fix: resolve timeout in payment processing",
      "docs: update API documentation",
      "refactor: extract billing service",
      "feat: add invoice PDF generation",
      "fix: handle edge case in date parsing",
      "chore: update dependencies",
      "feat: add webhook support",
      "fix: correct timezone handling",
      "test: add integration tests for sync"
    ]

    commit_messages.map.with_index do |message, i|
      {
        sha: SecureRandom.hex(20),
        message: message,
        author: @user.name || @user.github_username,
        committed_at: base_time - (i * rand(1..8)).hours
      }
    end
  end

  def real_github_request(etag)
    conn = Faraday.new(url: "https://api.github.com") do |f|
      f.request :json
      f.response :json
      f.adapter Faraday.default_adapter
    end

    headers = { "Accept" => "application/vnd.github.v3+json" }
    headers["If-None-Match"] = etag if etag.present?

    response = conn.get("/repos/#{@repository.full_name}/commits", { per_page: 30 }, headers)

    case response.status
    when 304
      raise NotModified
    when 200
      response.body.map do |commit|
        {
          sha: commit["sha"],
          message: commit.dig("commit", "message"),
          author: commit.dig("commit", "author", "name"),
          committed_at: Time.parse(commit.dig("commit", "author", "date"))
        }
      end
    else
      logger.error("GitHub API error: #{response.status}")
      []
    end
  end

  def store_in_cache(cache_key, commits)
    Rails.cache.write(cache_key, {
      commits: commits,
      cached_at: Time.current,
      etag: generate_etag(commits)
    }, expires_in: 24.hours)
  end

  def generate_etag(commits)
    Digest::MD5.hexdigest(commits.to_json)
  end

  def record_cache_hit(cached_data, validated: false)
    age_hours = calculate_cache_age_hours(cached_data)

    Metrics.github_cache_hit
    Metrics.github_cache_age(age_hours)

    logger.info(
      "Cache hit for repository",
      event: "github_cache_hit",
      repository_id: @repository.id,
      cache_age_hours: age_hours,
      validated_with_api: validated,
      etag: cached_data[:etag]
    )
  end

  def record_cache_miss
    Metrics.github_cache_miss
  end

  def record_api_call(status: 200, duration: 0)
    Metrics.github_api_call(status: status)
    Metrics.github_api_duration(duration)

    logger.info(
      "GitHub API call",
      event: "github_api_call",
      repository_id: @repository.id,
      repository_name: @repository.full_name,
      status: status
    )
  end

  def simulate_latency
    # Always add realistic API latency for GitHub calls
    # slow_mode adds even more latency for dramatic effect
    base_latency = rand(0.6..0.9)  # 600-900ms like real GitHub API
    extra_latency = slow_mode? ? rand(0.5..1.5) : 0
    sleep(base_latency + extra_latency)
  end

  def mock_mode?
    ENV.fetch("GITHUB_MOCK_MODE", "true") == "true"
  end

  def stale_cache_mode?
    ENV.fetch("GITHUB_STALE_CACHE", "false") == "true"
  end

  def slow_mode?
    ENV.fetch("GITHUB_SLOW_MODE", "false") == "true"
  end

  def force_refresh?
    ENV.fetch("GITHUB_FORCE_REFRESH", "false") == "true"
  end

  def cache_age_offset_hours
    ENV.fetch("GITHUB_CACHE_AGE_OFFSET_HOURS", "0").to_f
  end

  def calculate_cache_age_hours(cached_data)
    real_age = (Time.current - cached_data[:cached_at]) / 1.hour
    (real_age + cache_age_offset_hours).round(2)
  end

  def tracing_enabled?
    %w[traces full].include?(ENV.fetch("OBSERVABILITY_LEVEL", "none"))
  end

  def with_span(name, attributes = {})
    return yield(nil) unless tracing_enabled?

    @tracer.in_span(name, attributes: attributes) do |span|
      yield(span)
    end
  end
end
