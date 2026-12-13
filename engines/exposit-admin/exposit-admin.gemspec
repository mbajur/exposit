require_relative "../exposit-core/lib/exposit/core/version"

Gem::Specification.new do |spec|
  spec.name        = "exposit-admin"
  spec.version     = Exposit::Core::VERSION
  spec.authors     = [ "Exposit" ]
  spec.summary     = "Exposit admin: the node tree, media, templates and settings."
  spec.license     = "MIT"
  spec.required_ruby_version = ">= 3.4"

  spec.files = Dir["{app,config,lib,vendor}/**/*"]

  spec.add_dependency "exposit-core", Exposit::Core::VERSION
  spec.add_dependency "importmap-rails"
  spec.add_dependency "turbo-rails"
  spec.add_dependency "stimulus-rails"
  spec.add_dependency "lexxy", "~> 1.0"
end
