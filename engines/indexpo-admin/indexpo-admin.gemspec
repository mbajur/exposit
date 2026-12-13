require_relative "../indexpo-core/lib/indexpo/core/version"

Gem::Specification.new do |spec|
  spec.name        = "indexpo-admin"
  spec.version     = Indexpo::Core::VERSION
  spec.authors     = [ "Indexpo" ]
  spec.summary     = "Indexpo admin: the node tree, media, templates and settings."
  spec.license     = "MIT"
  spec.required_ruby_version = ">= 3.4"

  spec.files = Dir["{app,config,lib,vendor}/**/*"]

  spec.add_dependency "indexpo-core", Indexpo::Core::VERSION
  spec.add_dependency "importmap-rails"
  spec.add_dependency "turbo-rails"
  spec.add_dependency "stimulus-rails"
  spec.add_dependency "lexxy", "~> 1.0"
end
