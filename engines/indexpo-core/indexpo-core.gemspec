require_relative "lib/indexpo/core/version"

Gem::Specification.new do |spec|
  spec.name        = "indexpo-core"
  spec.version     = Indexpo::Core::VERSION
  spec.authors     = [ "Indexpo" ]
  spec.summary     = "Indexpo models, migrations and Liquid templates, shared by indexpo-admin and indexpo-front."
  spec.license     = "MIT"
  spec.required_ruby_version = ">= 3.4"

  spec.files = Dir["{app,config,db,lib}/**/*"]

  spec.add_dependency "rails", "~> 8.1.3"
  spec.add_dependency "devise", "~> 5.0"
  spec.add_dependency "liquid", "~> 5.14"
  spec.add_dependency "awesome_nested_set", "~> 3.9"
  spec.add_dependency "positioning", "~> 0.5.0"
  spec.add_dependency "image_processing", "~> 2.0.1"
end
