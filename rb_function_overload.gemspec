# frozen_string_literal: true

require_relative "lib/rb_function_overload/version"

Gem::Specification.new do |spec|
  spec.name          = "rb_function_overload"
  spec.version       = RbFunctionOverload::VERSION
  spec.authors       = ["Ishaan Bhela"]
  spec.email         = ["ishaan@example.com"]
  spec.summary       = "Argument-count-based method overloading for Ruby."
  spec.description   = "Declare multiple implementations of the same instance method " \
                       "and dispatch between them by the number of positional arguments."
  spec.homepage      = "https://github.com/Ishaan453/rb-function-overload"
  spec.license       = "MIT"

  spec.required_ruby_version = ">= 3.0"

  spec.metadata["homepage_uri"]          = spec.homepage
  spec.metadata["source_code_uri"]       = spec.homepage
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files         = Dir["lib/**/*.rb", "README.md", "LICENSE"]
  spec.require_paths = ["lib"]

  # No runtime dependencies on purpose.
  spec.add_development_dependency "rake", "~> 13.0"
  spec.add_development_dependency "rspec", "~> 3.12"
end
