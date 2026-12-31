require_relative "lib/exposit/core/version"

Gem::Specification.new do |spec|
  spec.name        = "exposit-core"
  spec.version     = Exposit::Core::VERSION
  spec.authors     = [ "Exposit" ]
  spec.summary     = "Exposit models, migrations and Liquid templates, shared by exposit-admin and exposit-front."
  spec.license     = "MIT"
  spec.required_ruby_version = ">= 3.4"

  spec.files = Dir["{app,config,db,lib}/**/*"]

  spec.add_dependency "rails", "~> 8.1.3"
  spec.add_dependency "devise", "~> 5.0"
  spec.add_dependency "ahoy_matey", "~> 5.5"
  spec.add_dependency "maxmind-db", "~> 1.5"
  spec.add_dependency "liquid", "~> 5.14"
  spec.add_dependency "awesome_nested_set", "~> 3.9"
  spec.add_dependency "positioning", "~> 0.5.0"
  spec.add_dependency "image_processing", ">= 2.0.1", "< 2.4.0"
  spec.add_dependency "ruby-vips", "~> 2.3"
end
