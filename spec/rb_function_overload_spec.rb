# frozen_string_literal: true

RSpec.describe RbFunctionOverload do
  # Builds an anonymous class that includes RbFunctionOverload and evaluates +body+ in it.
  def build_class(&body)
    Class.new do
      include RbFunctionOverload
      class_eval(&body)
    end
  end

  describe "dispatch by argument count" do
    let(:calculator) do
      build_class do
        overload(:add) { |a| a }
        overload(:add) { |a, b| a + b }
        overload(:add) { |a, b, c| a + b + c }
      end.new
    end

    it "dispatches a single-argument overload" do
      expect(calculator.add(10)).to eq(10)
    end

    it "dispatches multiple-argument overloads" do
      expect(calculator.add(10, 20)).to eq(30)
      expect(calculator.add(10, 20, 30)).to eq(60)
    end

    it "supports a zero-argument overload" do
      greeter = build_class do
        overload(:greet) { "hello" }
        overload(:greet) { |name| "hello #{name}" }
      end.new

      expect(greeter.greet).to eq("hello")
      expect(greeter.greet("Ishaan")).to eq("hello Ishaan")
    end

    it "accepts the do...end form of the DSL" do
      klass = build_class do
        overload :double do |x|
          x * 2
        end
      end

      expect(klass.new.double(4)).to eq(8)
    end

    it "accepts a lambda passed with &" do
      klass = build_class do
        overload :square, &->(x) { x * x }
      end

      expect(klass.new.square(3)).to eq(9)
    end

    it "supports numbered block parameters" do
      klass = build_class do
        overload(:pair) { _1 + _2 }
      end

      expect(klass.new.pair(1, 2)).to eq(3)
    end

    it "does not auto-splat a single Array argument" do
      klass = build_class do
        overload(:first_of) { |list| list.first }
      end

      expect(klass.new.first_of([7, 8])).to eq(7)
    end

    it "treats a trailing hash as one positional argument" do
      klass = build_class do
        overload(:opts) { |h| h }
        overload(:opts) { |a, h| [a, h] }
      end.new

      expect(klass.opts(a: 1)).to eq({ a: 1 })
      expect(klass.opts(1, b: 2)).to eq([1, { b: 2 }])
    end

    it "allows `next` to return early from an implementation" do
      klass = build_class do
        overload(:early) do |x|
          next :small if x < 10

          :big
        end
      end.new

      expect(klass.early(1)).to eq(:small)
      expect(klass.early(100)).to eq(:big)
    end

    it "returns the method name from overload, like def" do
      klass = Class.new { include RbFunctionOverload }
      expect(klass.overload(:foo) { 1 }).to eq(:foo)
    end

    it "accepts the method name as a String" do
      klass = build_class { overload("shout") { |s| s.upcase } }
      expect(klass.new.shout("hi")).to eq("HI")
    end
  end

  describe "errors" do
    let(:calculator) do
      build_class do
        overload(:add) { |a| a }
        overload(:add) { |a, b| a + b }
        overload(:add) { |a, b, c| a + b + c }
      end.new
    end

    it "raises ArgumentError when no overload matches" do
      expect { calculator.add(1, 2, 3, 4) }
        .to raise_error(ArgumentError, /`add'.*given 4, expected 1, 2 or 3/)
    end

    it "raises ArgumentError when calling with zero arguments and no zero overload" do
      expect { calculator.add }
        .to raise_error(ArgumentError, /given 0, expected 1, 2 or 3/)
    end

    it "reports a single available arity without a list" do
      klass = build_class { overload(:one) { |a| a } }

      expect { klass.new.one(1, 2) }
        .to raise_error(ArgumentError, /given 2, expected 1\)/)
    end

    it "raises a meaningful error on duplicate registration" do
      klass = build_class { overload(:add) { |a, b| a + b } }

      expect { klass.overload(:add) { |x, y| x * y } }
        .to raise_error(RbFunctionOverload::DuplicateOverloadError,
                        /overload :add with 2 arguments is already defined/)
    end

    it "keeps the original implementation after a rejected duplicate" do
      klass = build_class { overload(:add) { |a, b| a + b } }
      begin
        klass.overload(:add) { |x, y| x * y }
      rescue RbFunctionOverload::DuplicateOverloadError
        nil
      end

      expect(klass.new.add(2, 3)).to eq(5)
    end

    it "raises when no block is given" do
      klass = Class.new { include RbFunctionOverload }

      expect { klass.overload(:nothing) }
        .to raise_error(RbFunctionOverload::InvalidOverloadError, /requires a block/)
    end

    {
      "optional parameters" => proc { |a, b = 1| a + b },
      "variadic parameters" => proc { |*args| args },
      "keyword parameters" => proc { |a, k: 1| [a, k] },
      "required keyword parameters" => proc { |a, k:| [a, k] },
      "keyword rest parameters" => proc { |a, **opts| [a, opts] },
      "block parameters" => proc { |a, &blk| [a, blk] }
    }.each do |label, implementation|
      it "rejects #{label} (out of scope for v0.1)" do
        klass = Class.new { include RbFunctionOverload }

        expect { klass.overload(:bad, &implementation) }
          .to raise_error(RbFunctionOverload::InvalidOverloadError, /only supports plain required/)
      end
    end

    it "does not define the method when the first registration is rejected" do
      klass = Class.new { include RbFunctionOverload }
      begin
        klass.overload(:bad) { |a, b = 1| a + b }
      rescue RbFunctionOverload::InvalidOverloadError
        nil
      end

      expect(klass.method_defined?(:bad)).to be(false)
    end
  end

  describe "independence and coexistence" do
    let(:klass) do
      build_class do
        overload(:add) { |a| a }
        overload(:add) { |a, b| a + b }
        overload(:label) { "none" }
        overload(:label) { |x| "label:#{x}" }
        overload(:label) { |x, y| "label:#{x}-#{y}" }

        def plain(x)
          "plain:#{x}"
        end
      end
    end

    it "keeps multiple overloaded methods independent" do
      obj = klass.new

      expect(obj.add(1, 2)).to eq(3)
      expect(obj.label).to eq("none")
      expect(obj.label(1)).to eq("label:1")
      expect(obj.label(1, 2)).to eq("label:1-2")
    end

    it "does not leak arities between method names" do
      expect { klass.new.add(1, 2, 3) }.to raise_error(ArgumentError, /`add'/)
    end

    it "leaves normal methods untouched" do
      expect(klass.new.plain(5)).to eq("plain:5")
      expect { klass.new.plain }.to raise_error(ArgumentError, /wrong number of arguments/)
    end

    it "does not share overloads between classes" do
      other = build_class { overload(:add) { |a, b, c| a * b * c } }

      expect(other.new.add(2, 3, 4)).to eq(24)
      expect { other.new.add(1) }.to raise_error(ArgumentError)
      expect(klass.new.add(1)).to eq(1)
    end
  end

  describe "instance context" do
    let(:klass) do
      build_class do
        def initialize(base)
          @base = base
        end

        overload(:total) { @base }
        overload(:total) { |x| @base + x }
        overload(:total) { |x, y| helper(x) + y }
        overload(:me) { self }

        def helper(x)
          x * 10
        end

        private

        def secret
          :hidden
        end
      end
    end

    it "gives implementations access to instance variables" do
      expect(klass.new(100).total).to eq(100)
      expect(klass.new(100).total(5)).to eq(105)
    end

    it "lets implementations call other instance methods" do
      expect(klass.new(0).total(2, 3)).to eq(23)
    end

    it "runs implementations with the receiver as self" do
      obj = klass.new(1)
      expect(obj.me).to equal(obj)
    end

    it "lets implementations call private methods" do
      with_private = build_class do
        overload(:reveal) { secret }

        private

        def secret
          :hidden
        end
      end

      expect(with_private.new.reveal).to eq(:hidden)
    end

    it "keeps state separate between instances" do
      a = klass.new(1)
      b = klass.new(2)

      expect([a.total, b.total]).to eq([1, 2])
    end
  end

  describe "inheritance (calling only)" do
    it "lets subclass instances call overloads defined on the parent" do
      parent = build_class do
        overload(:add) { |a| a }
        overload(:add) { |a, b| a + b }
      end
      child = Class.new(parent)

      expect(child.new.add(1)).to eq(1)
      expect(child.new.add(1, 2)).to eq(3)
    end
  end

  it "exposes a version" do
    expect(RbFunctionOverload::VERSION).to match(/\A\d+\.\d+\.\d+\z/)
  end
end
