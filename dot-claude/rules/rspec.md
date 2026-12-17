---
paths:
  - "**/spec/**/*.rb"
  - "**/test/**/*.rb"
  - "**/*_spec.rb"
  - "**/*_test.rb"
---

# RSpec rules

## Matchers

- Prefer `have_attributes` over multiple separate expectations on the same
  object: `expect(subscription).to have_attributes(plan_code: "pro", seats: 5)`.
- When a test does need multiple expectations, annotate it with
  `:aggregate_failures` so every failure is reported, not just the first.
- Prefer predicate matchers (`be_*`, `have_*`) when the object has a
  predicate method: `expect(file).to be_open` instead of
  `expect(file.open?).to eq(true)`, `expect(params).to have_key(:id)`
  instead of `expect(params.has_key?(:id)).to eq(true)`.

## Test data

Set up data with factory_bot factories. A factory contains only what the
validations and database constraints need to pass — nothing more. If a test
asserts on a value, the test must set that value explicitly; never rely on a
factory default. If a value needs to be unique, the factory generates a
default with a truly random component — not a bare sequence. A sequence only
counts up within a single process, so it restarts from the beginning every
time the server, console, or seed script boots and collides with existing
data. Combine the sequence with randomness (or use a UUID/`SecureRandom`
value) so the default is unique across processes, not just within one test
run:

```ruby
# Bad — restarts at 1 on every boot, collides outside the test suite
sequence(:email) { |n| "user#{n}@example.com" }

# Good — the random component makes it unique across processes
sequence(:email) { |n| "user-#{n}-#{SecureRandom.hex(4)}@example.com" }
```

## Verifying doubles

Use verifying doubles so stubs stay anchored to real signatures — a naive
`double` keeps passing when the real contract changes, and the suite lies:

```ruby
subject(:processor) { described_class.new(repository:, error_tracker:, factory:) }

let(:repository) { instance_double(Pubsub::MessageRepository) }
let(:error_tracker) { class_spy(Sentry) }
let(:factory) { instance_double(Pubsub::MessageProcessorFactory) }
```

## Roles and hierarchies: shared_examples

Document duck types and shared role/inheritance contracts with
`shared_examples` — a duck type without shared tests is only a verbal
agreement. Every class playing the role includes the same examples, so a new
player that forgets a method fails immediately:

```ruby
RSpec.shared_examples "transaction line role" do
  it { is_expected.to respond_to(:reportable?) }
  it { is_expected.to respond_to(:calculate_price) }
  it { is_expected.to respond_to(:new_record) }
end

RSpec.describe FulfillmentLine do
  it_behaves_like "transaction line role"
end
```

Keep shared examples in `spec/support/shared_examples/`, one file per role.

Test an abstract superclass through a minimal concrete subclass defined in
the spec (`TransactionDouble < Transaction`), and assert that abstract hooks
raise `NotImplementedError` on the base class.
