return unless %w[logs full].include?(ENV.fetch("OBSERVABILITY_LEVEL", "none"))

SemanticLogger.default_level = :info

Rails.application.config.rails_semantic_logger.semantic = true
Rails.application.config.rails_semantic_logger.started = true
Rails.application.config.rails_semantic_logger.processing = true
Rails.application.config.rails_semantic_logger.rendered = true
