return unless %w[metrics full].include?(ENV.fetch("OBSERVABILITY_LEVEL", "none"))

require "prometheus_exporter/middleware"
require "prometheus_exporter/instrumentation"

Rails.application.config.middleware.unshift PrometheusExporter::Middleware

PrometheusExporter::Instrumentation::Process.start(type: "web")
