lib = File.expand_path("../lib", __FILE__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)
require "better_pluck/version"

Gem::Specification.new do |spec|
  spec.name          = "better_pluck"
  spec.version       = BetterPluck::VERSION
  spec.authors       = ["NazarK"]
  spec.email         = ["nazar.kuliev@gmail.com"]

  spec.summary       = "Pluck with methods for ActiveRecord"
  spec.description   = "Convert arrays of AR objects to Struct objects including virtual methods."
  spec.homepage      = "https://github.com/NazarK/better_pluck"
  spec.license       = "MIT"

  spec.files         = `git ls-files -z`.split("\x0")
  spec.bindir        = "exe"
  spec.executables   = spec.files.grep(%r{^exe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]
  spec.required_ruby_version = ">= 2.7.0"

  spec.add_dependency "activerecord", ">= 6.0", "< 9.0"
  spec.add_dependency "activesupport", ">= 6.0", "< 9.0"
  spec.add_dependency "concurrent-ruby", "~> 1.0"
  spec.add_dependency "method_source", "~> 1.0"

  spec.add_development_dependency "bundler", "~> 2.0"
  spec.add_development_dependency "rake", "~> 13.0"
end
