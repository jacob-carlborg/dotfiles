---
paths:
  - "**/spec/**/*.rb"
  - "**/test/**/*.rb"
  - "**/*_spec.rb"
  - "**/*_test.rb"
  - "**/test/**/*.ts"
  - "**/*.test.ts"
  - "**/*.test.tsx"
  - "**/*.spec.ts"
  - "**/*.spec.tsx"
---

# Testing rules

Test along the edges of an object, through its public interface — never its
private methods or internals. Test each thing once, in its proper place:

| Message           | Test it? | How |
|-------------------|----------|-----|
| Incoming          | Yes      | Assert on the return value / resulting state |
| Outgoing command  | Yes      | Mock: verify the message is sent with the right arguments |
| Outgoing query    | No       | The receiver's own spec covers it |
| Private (to self) | No       | Covered through the public methods that call it |

Never mock or stub the object under test — not even a single method on it
(no partial doubles on `subject`). If the object seems to need its own
methods stubbed to be testable, a collaborator is missing from its design:
extract the behavior into a collaborator and inject it.

Bad — peeks at a private method, so any rename or refactor breaks it even
when behavior is unchanged:

```ruby
it "charges the card" do
  expect(payment).to receive(:charge_card).with(100, "EUR")
  payment.process_payment(order)
end
```

Good — incoming message, asserted on its result:

```ruby
it "renders the title and its sections" do
  report = Report.new(title: "Q2", sections: [TextSection.new(data: "Strong growth.")])
  expect(report.render).to eq("# Q2\n\nStrong growth.")
end
```

Good — outgoing command, verified with a mock (and nothing more):

```ruby
it "tells the payment method to process the payment" do
  expect(payment_method).to receive(:process_payment).with(purchase)
  purchase.perform
end
```

Never stub or mock an outgoing query (`expect(section).to receive(:render)`)
— that couples the test to an implementation detail the receiver's spec
already covers.

## Pain is a design signal

If a test is painful to set up or drags in many collaborators, treat it as a
design smell in the code — usually missing dependency injection or an object
that knows too much — not as a testing problem to be worked around.
