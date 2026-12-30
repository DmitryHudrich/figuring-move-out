module counter::admin;

use sui::{coin::Coin, sui::SUI};

public struct AdminCap has key {
    id: UID,
}

fun init(ctx: &mut TxContext) {
    transfer::transfer(AdminCap { id: object::new(ctx) }, ctx.sender());
}

public fun reset(_: &AdminCap, counter: &mut counter::counter::Counter) {
    counter::counter::reset(counter)
}

public fun withdraw(
    _: &AdminCap,
    counter: &mut counter::counter::Counter,
    ctx: &mut TxContext,
): Coin<SUI> {
    counter::counter::withdraw(counter, ctx)
}

#[test]
fun admin_can_withdraw() {
    let admin = @0xA;
    let mut s = test_scenario::begin(admin);
    init(s.ctx());

    s.next_tx(admin);
    counter_mod::create(s.ctx());

    s.next_tx(admin);
    let cap = s.take_from_sender<AdminCap>();
    let mut counter = s.take_shared<Counter>();

    counter_mod::increment(&mut counter, coin::mint_for_testing<SUI>(100, s.ctx()));
    counter_mod::increment(&mut counter, coin::mint_for_testing<SUI>(100, s.ctx()));

    let money = withdraw(&cap, &mut counter, s.ctx());
    assert!(money.value() == 200);

    destroy(money);
    s.return_to_sender(cap);
    test_scenario::return_shared(counter);
    s.end();
}

#[test_only]
use std::unit_test::{assert_eq, destroy};
#[test_only]
use sui::{coin, test_scenario};
#[test_only]
use counter::counter::{Self as counter_mod, Counter};

#[test_only]
fun paid_counter(payments: u64, ctx: &mut TxContext): Counter {
    // `create` only shares, so run it in its own scenario and take the object out.
    let mut scenario = test_scenario::begin(@0xC);
    counter_mod::create(scenario.ctx());
    scenario.next_tx(@0xC);
    let mut counter = scenario.take_shared<Counter>();
    payments.do!(|_| counter_mod::increment(&mut counter, coin::mint_for_testing(100, ctx)));
    scenario.end();
    counter
}

#[test]
fun init_sends_admin_cap_to_publisher_only() {
    let publisher = @0xA;
    let mut scenario = test_scenario::begin(publisher);
    init(scenario.ctx());

    scenario.next_tx(publisher);
    assert!(scenario.has_most_recent_for_sender<AdminCap>());

    scenario.next_tx(@0xB);
    assert!(!scenario.has_most_recent_for_sender<AdminCap>());

    scenario.end();
}

#[test]
fun admin_can_reset() {
    let ctx = &mut tx_context::dummy();
    let cap = AdminCap { id: object::new(ctx) };
    let mut counter = paid_counter(2, ctx);

    reset(&cap, &mut counter);
    assert_eq!(counter.value(), 0);

    // Reset leaves the collected payments in the bank.
    let money = withdraw(&cap, &mut counter, ctx);
    assert_eq!(money.value(), 200);

    destroy(money);
    destroy(counter);
    destroy(cap);
}

#[test]
fun second_withdraw_returns_zero() {
    let ctx = &mut tx_context::dummy();
    let cap = AdminCap { id: object::new(ctx) };
    let mut counter = paid_counter(1, ctx);

    let first = withdraw(&cap, &mut counter, ctx);
    let second = withdraw(&cap, &mut counter, ctx);
    assert_eq!(first.value(), 100);
    assert_eq!(second.value(), 0);
    assert_eq!(counter.value(), 1);

    destroy(first);
    destroy(second);
    destroy(counter);
    destroy(cap);
}

#[test]
fun admin_actions_affect_only_the_given_counter() {
    let ctx = &mut tx_context::dummy();
    let cap = AdminCap { id: object::new(ctx) };
    let mut first = paid_counter(1, ctx);
    let mut second = paid_counter(2, ctx);

    reset(&cap, &mut first);
    let money = withdraw(&cap, &mut first, ctx);
    assert_eq!(money.value(), 100);
    assert_eq!(second.value(), 2);

    let rest = withdraw(&cap, &mut second, ctx);
    assert_eq!(rest.value(), 200);

    destroy(money);
    destroy(rest);
    destroy(first);
    destroy(second);
    destroy(cap);
}
