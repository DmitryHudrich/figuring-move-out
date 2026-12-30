module counter::counter;

use sui::{balance::{Self, Balance}, coin::Coin, event, sui::SUI};

#[error]
const EWrongPayment: vector<u8> = b"Needs 100 MIST";

public struct Incremented has copy, drop {
    new_value: u64,
}

public struct Counter has key {
    id: UID,
    value: u64,
    bank: Balance<SUI>,
}

public fun create(ctx: &mut TxContext) {
    transfer::share_object(Counter {
        id: object::new(ctx),
        value: 0,
        bank: balance::zero<SUI>(),
    });
}

public fun value(counter: &Counter): u64 {
    counter.value
}

public fun increment(counter: &mut Counter, payment: Coin<SUI>) {
    assert!(payment.value() == 100, EWrongPayment);
    counter.value = counter.value + 1;
    counter.bank.join(payment.into_balance());
    event::emit(Incremented { new_value: counter.value })
}

public(package) fun reset(counter: &mut Counter) { counter.value = 0; }

public(package) fun withdraw(counter: &mut Counter, ctx: &mut TxContext): Coin<SUI> {
    counter.bank.withdraw_all().into_coin(ctx)
}

// === Tests ===

#[test_only]
use std::unit_test::{assert_eq, destroy};
#[test_only]
use sui::{coin, test_scenario};

#[test_only]
fun new_for_testing(ctx: &mut TxContext): Counter {
    Counter { id: object::new(ctx), value: 0, bank: balance::zero() }
}

#[test_only]
fun pay(counter: &mut Counter, amount: u64, ctx: &mut TxContext) {
    counter.increment(coin::mint_for_testing(amount, ctx));
}

#[test]
fun create_shares_empty_counter() {
    let mut scenario = test_scenario::begin(@0xA);
    create(scenario.ctx());

    // A different sender can take it, so the object is shared.
    scenario.next_tx(@0xB);
    let counter = scenario.take_shared<Counter>();
    assert_eq!(counter.value(), 0);
    assert_eq!(counter.bank.value(), 0);

    test_scenario::return_shared(counter);
    scenario.end();
}

#[test]
fun increment_adds_one_and_banks_payment() {
    let ctx = &mut tx_context::dummy();
    let mut counter = new_for_testing(ctx);

    pay(&mut counter, 100, ctx);
    assert_eq!(counter.value(), 1);
    assert_eq!(counter.bank.value(), 100);

    pay(&mut counter, 100, ctx);
    assert_eq!(counter.value(), 2);
    assert_eq!(counter.bank.value(), 200);

    destroy(counter);
}

#[test]
fun increment_emits_event_with_new_value() {
    let ctx = &mut tx_context::dummy();
    let mut counter = new_for_testing(ctx);

    pay(&mut counter, 100, ctx);
    pay(&mut counter, 100, ctx);

    let events = event::events_by_type<Incremented>();
    assert_eq!(events, vector[Incremented { new_value: 1 }, Incremented { new_value: 2 }]);

    destroy(counter);
}

#[test, expected_failure(abort_code = EWrongPayment)]
fun increment_aborts_on_zero_payment() {
    let ctx = &mut tx_context::dummy();
    let mut counter = new_for_testing(ctx);
    pay(&mut counter, 0, ctx);
    abort
}

#[test, expected_failure(abort_code = EWrongPayment)]
fun increment_aborts_on_underpayment() {
    let ctx = &mut tx_context::dummy();
    let mut counter = new_for_testing(ctx);
    pay(&mut counter, 99, ctx);
    abort
}

#[test, expected_failure(abort_code = EWrongPayment)]
fun increment_aborts_on_overpayment() {
    let ctx = &mut tx_context::dummy();
    let mut counter = new_for_testing(ctx);
    pay(&mut counter, 101, ctx);
    abort
}

#[test]
fun reset_zeroes_value_and_keeps_bank() {
    let ctx = &mut tx_context::dummy();
    let mut counter = new_for_testing(ctx);
    pay(&mut counter, 100, ctx);

    counter.reset();
    assert_eq!(counter.value(), 0);
    assert_eq!(counter.bank.value(), 100);

    // Counting restarts from zero.
    pay(&mut counter, 100, ctx);
    assert_eq!(counter.value(), 1);

    destroy(counter);
}

#[test]
fun withdraw_drains_bank_and_keeps_value() {
    let ctx = &mut tx_context::dummy();
    let mut counter = new_for_testing(ctx);
    pay(&mut counter, 100, ctx);
    pay(&mut counter, 100, ctx);

    let money = counter.withdraw(ctx);
    assert_eq!(money.value(), 200);
    assert_eq!(counter.bank.value(), 0);
    assert_eq!(counter.value(), 2);

    destroy(money);
    destroy(counter);
}

#[test]
fun withdraw_from_empty_bank_returns_zero_coin() {
    let ctx = &mut tx_context::dummy();
    let mut counter = new_for_testing(ctx);

    let money = counter.withdraw(ctx);
    assert_eq!(money.value(), 0);

    destroy(money);
    destroy(counter);
}
