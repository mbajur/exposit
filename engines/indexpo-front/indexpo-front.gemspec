require_relative "../indexpo-core/lib/indexpo/core/version"

Gem::Specification.new do |spec|
  spec.name        = "indexpo-front"
  spec.version     = Indexpo::Core::VERSION
  spec.authors     = [ "Indexpo" ]
  spec.summary     = "Indexpo front: the public website, rendered from the active Liquid template."
  spec.license     = "MIT"
  spec.required_ruby_version = ">= 3.4"

  spec.files = Dir["{app,config,lib}/**/*"]

  spec.add_dependency "indexpo-core", Indexpo::Core::VERSION
end
