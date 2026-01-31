return unless %w[traces full].include?(ENV.fetch("OBSERVABILITY_LEVEL", "none"))

require "opentelemetry/sdk"
require "opentelemetry/exporter/otlp"
require "opentelemetry/instrumentation/all"

OpenTelemetry::SDK.configure do |c|
  c.service_name = "billmycommits-demo"
  c.service_version = "1.0.0"

  c.use_all({
    "OpenTelemetry::Instrumentation::Rails" => { enable_recognize_route: true },
    "OpenTelemetry::Instrumentation::ActiveRecord" => { db_statement: :include },
    "OpenTelemetry::Instrumentation::Redis" => { db_statement: :include },
    "OpenTelemetry::Instrumentation::Faraday" => { peer_service: "github-api" },
    "OpenTelemetry::Instrumentation::PG" => { enabled: false }  # Conflicts with prometheus_exporter
  })
end
