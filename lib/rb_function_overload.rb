# frozen_string_literal: true

require_relative "rb_function_overload/version"
require_relative "rb_function_overload/registry"
require_relative "rb_function_overload/dispatcher"

# Adds argument-count-based method overloading to a class:
#
#   class Calculator
#     include RbFunctionOverload
#
#     overload(:add) { |a| a }
#     overload(:add) { |a, b| a + b }
#   end
#
#   Calculator.new.add(1)    # => 1
#   Calculator.new.add(1, 2) # => 3
module RbFunctionOverload
  class Error < StandardError; end

  # The same method name was overloaded twice with the same argument count.
  class DuplicateOverloadError < Error; end

  # The overload declaration itself is unusable (no block, or a signature
  # outside the scope of v0.1).
  class InvalidOverloadError < Error; end

  def self.included(base)
    base.extend(ClassMethods)
  end

  module ClassMethods
    # Declares one implementation of +name+. The argument count is taken from
    # the block's parameters. Returns +name+ as a Symbol, like `def` does.
    def overload(name, &block)
      name = name.to_sym
      registry = overload_registries[name] || Registry.new(name)

      # Validates and stores the block; raises before anything is installed.
      registry.register(block)

      unless overload_registries.key?(name)
        overload_registries[name] = registry
        Dispatcher.install(self, registry)
      end

      name
    end

    private

    def overload_registries
      @overload_registries ||= {}
    end
  end
end
