# frozen_string_literal: true

module RbFunctionOverload
  # Installs the public method that routes calls to the right implementation.
  module Dispatcher
    # Defines +registry.name+ on +klass+. The registry is captured by the
    # closure (rather than looked up via self.class), so inherited calls keep
    # working in subclasses.
    def self.install(klass, registry)
      klass.define_method(registry.name) do |*args|
        Dispatcher.dispatch(self, registry, args)
      end
    end

    # Runs the implementation matching args.size with +receiver+ as self.
    def self.dispatch(receiver, registry, args)
      implementation = registry.fetch(args.size)
      raise ArgumentError, no_match_message(registry, args.size) unless implementation

      receiver.instance_exec(*args, &implementation)
    end

    def self.no_match_message(registry, given)
      "wrong number of arguments for overloaded method `#{registry.name}' " \
        "(given #{given}, expected #{to_sentence(registry.arities)})"
    end
    private_class_method :no_match_message

    def self.to_sentence(numbers)
      return numbers.first.to_s if numbers.size == 1

      "#{numbers[0..-2].join(', ')} or #{numbers.last}"
    end
    private_class_method :to_sentence
  end
end
