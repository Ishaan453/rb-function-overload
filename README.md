# RbFunctionOverload

Argument-count-based method overloading for Ruby, with no runtime dependencies.

Ruby keeps only the last definition of a method name. RbFunctionOverload lets you
declare several implementations of the same instance method and picks the right
one from the **number of positional arguments** in the call.

```ruby
require "rb_function_overload"

class Calculator
  include RbFunctionOverload

  overload(:add) { |a| a }
  overload(:add) { |a, b| a + b }
  overload(:add) { |a, b, c| a + b + c }
end

calculator = Calculator.new
calculator.add(10)          # => 10
calculator.add(10, 20)      # => 30
calculator.add(10, 20, 30)  # => 60
calculator.add(1, 2, 3, 4)  # ArgumentError: wrong number of arguments for
                            #   overloaded method `add' (given 4, expected 1, 2 or 3)
```

## Installation

```ruby
gem "rb_function_overload"
```

Requires Ruby 3.0 or newer. The test suite has been run on Ruby 3.2.

## The DSL

```ruby
overload(:name) { |a, b| ... }
overload :name do |a, b|
  ...
end
```

Inside `do ... end`, you write ordinary Ruby—local variables, conditionals,
instance variables (`@ivars`), helper method calls, and `next` for early returns:

```ruby
class PriceCalculator
  include RbFunctionOverload

  def initialize(tax_rate)
    @tax_rate = tax_rate
  end

  overload :total do |amount|
    next 0 if amount <= 0

    with_tax(amount)
  end

  overload :total do |amount, discount|
    discounted = [amount - discount, 0].max
    next 0 if discounted.zero?

    subtotal = with_tax(discounted)
    subtotal.round(2)
  end

  private

  def with_tax(amount)
    amount * (1 + @tax_rate)
  end
end

calc = PriceCalculator.new(0.25)
calc.total(-5)       # => 0
calc.total(100)      # => 125.0
calc.total(100, 15)  # => 106.25
```

- The argument count is read from the block's parameters. There is no separate
  count argument.
- Use `do ... end` or parenthesised `{ ... }`. Writing `overload :add { ... }`
  attaches the braces to `:add` and is a syntax error. (`overload :add, do ... end`
  with a comma is also a syntax error.)
- Blocks run with the receiving object as `self` (via `instance_exec`), so they can
  read instance variables and call any instance method, including private ones.
- `overload` returns the method name as a Symbol.

## Errors

| Situation | Error |
| --- | --- |
| Called with a count that has no overload | `ArgumentError` |
| Same name and same count declared twice | `RbFunctionOverload::DuplicateOverloadError` |
| No block, or a signature outside v0.1 scope | `RbFunctionOverload::InvalidOverloadError` |

`DuplicateOverloadError` and `InvalidOverloadError` inherit from `RbFunctionOverload::Error`.
A rejected declaration changes nothing: the first rejected overload of a name does
not define the method, and a rejected duplicate leaves the original in place.

## Limitations (v0.1)

Only exact positional argument counts are supported. Not supported:

- type-based overloading
- optional or default parameters (`|a, b = 1|`), rejected with `InvalidOverloadError`
- keyword arguments, variadic `*args` and block parameters, also rejected
- class-method overloading
- inheritance beyond the basics (see below)

Behaviours worth knowing:

- **Keyword-style calls count as one positional hash.** `opts(a: 1)` is a call
  with one argument, because overload blocks cannot declare keywords.
- **Blocks passed to an overloaded method are not forwarded** to the implementation.
- **`return` inside an overload block raises `LocalJumpError`.** Use `next value`
  (or just make the value the last expression).
- **`super` inside an overload block is not supported.**
- **Overloading replaces an existing method of the same name.** Define normal
  methods under different names. A later plain `def` with the same name replaces
  the dispatcher, as ordinary Ruby redefinition does.
- **Inheritance:** subclass instances can call overloads defined on a parent class.
  Declaring `overload` for the same name in a subclass starts a new set of
  overloads that shadows the parent's rather than extending it.

## Development

```sh
bundle install
bundle exec rake        # runs the RSpec suite
```

## Design notes

- `Registry` holds one method's implementations, keyed by argument count, and
  rejects duplicates and unsupported signatures.
- `Dispatcher` installs the public method with `define_method` and routes each
  call with `instance_exec`.
- The argument count is read by defining the block as a method on a throwaway
  class, because `Proc#arity` is unreliable for blocks (`proc { |a = 1| }.arity`
  is `0`, and plain procs report required parameters as `:opt`).

## License

MIT
