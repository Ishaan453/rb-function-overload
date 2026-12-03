# frozen_string_literal: true

module RbFunctionOverload
  # Holds the implementations of ONE overloaded method, indexed by the number
  # of positional arguments each implementation takes.
  class Registry
    attr_reader :name

    def initialize(name)
      @name = name
      @implementations = {}
    end

    # Files +block+ under its positional argument count and returns that count.
    # Raises before storing anything if the block is missing, has an
    # unsupported signature, or duplicates an existing arity.
    def register(block)
      raise InvalidOverloadError, "overload :#{name} requires a block" if block.nil?

      arity = positional_arity(block)
      if @implementations.key?(arity)
        raise DuplicateOverloadError,
              "overload :#{name} with #{arity} #{arity == 1 ? 'argument' : 'arguments'} " \
              "is already defined"
      end

      @implementations[arity] = block
      arity
    end

    def fetch(arity)
      @implementations[arity]
    end

    # Sorted list of the argument counts that have an implementation.
    def arities
      @implementations.keys.sort
    end

    private

    # Proc#arity and Proc#parameters are unreliable for plain blocks:
    # `proc { |a = 1| }.arity` is 0 and `proc { |a| }.parameters` reports :opt.
    # Defining the block as a method gives it method semantics, so required
    # parameters are reported as :req and optional ones as :opt.
    def positional_arity(block)
      parameters = method_parameters(block)
      unsupported = parameters.map(&:first).uniq - [:req]
      unless unsupported.empty?
        raise InvalidOverloadError,
              "overload :#{name} only supports plain required positional parameters " \
              "(unsupported parameter kinds: #{unsupported.join(', ')})"
      end

      parameters.size
    end

    def method_parameters(block)
      Class.new { define_method(:probe, &block) }.instance_method(:probe).parameters
    end
  end
end
