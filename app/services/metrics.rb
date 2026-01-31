class Metrics
  class << self
    def enabled?
      %w[metrics full].include?(ENV.fetch("OBSERVABILITY_LEVEL", "none"))
    end

    def client
      return @null_client unless enabled?
      @client ||= PrometheusExporter::Client.default
    end

    def github_cache_hit
      return unless enabled?
      github_cache_hits_counter.observe(1)
    end

    def github_cache_miss
      return unless enabled?
      github_cache_misses_counter.observe(1)
    end

    def github_cache_age(age_hours)
      return unless enabled?
      github_cache_age_gauge.observe(age_hours)
    end

    def github_api_call(status:)
      return unless enabled?
      github_api_calls_counter.observe(1, status: status.to_s)
    end

    def github_api_duration(duration_seconds)
      return unless enabled?
      github_api_duration_histogram.observe(duration_seconds)
    end

    private

    def github_cache_hits_counter
      @github_cache_hits_counter ||= client.register(
        :counter,
        "github_cache_hits_total",
        "Total GitHub cache hits"
      )
    end

    def github_cache_misses_counter
      @github_cache_misses_counter ||= client.register(
        :counter,
        "github_cache_misses_total",
        "Total GitHub cache misses"
      )
    end

    def github_cache_age_gauge
      @github_cache_age_gauge ||= client.register(
        :gauge,
        "github_cache_age_hours",
        "Age of cached GitHub data in hours"
      )
    end

    def github_api_calls_counter
      @github_api_calls_counter ||= client.register(
        :counter,
        "github_api_calls_total",
        "Total GitHub API calls",
        labels: [ :status ]
      )
    end

    def github_api_duration_histogram
      @github_api_duration_histogram ||= client.register(
        :histogram,
        "github_api_duration_seconds",
        "GitHub API call duration"
      )
    end

    @null_client = Class.new do
      def register(*); self; end
      def observe(*); end
    end.new
  end
end
