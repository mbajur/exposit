require_relative "../exposit-core/lib/exposit/core/version"

Gem::Specification.new do |spec|
  spec.name        = "exposit-front"
  spec.version     = Exposit::Core::VERSION
  spec.authors     = [ "Exposit" ]
  spec.summary     = "Exposit front: the public website, rendered from the active Liquid template."
  spec.license     = "MIT"
  spec.required_ruby_version = ">= 3.4"

  spec.files = Dir["{app,config,lib}/**/*"]

  spec.add_dependency "exposit-core", Exposit::Core::VERSION
end
