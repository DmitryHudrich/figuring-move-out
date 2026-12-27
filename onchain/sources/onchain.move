module onchain::onchain;

use std::unit_test;

public struct Counter has key {
    id: UID,
    value: u64,
}

public fun create(ctx: &mut TxContext) {
    transfer::share_object(Counter { id: object::new(ctx), value: 0 });
}

public fun value(counter: &Counter): u64 {
    counter.value
}

public fun increment(counter: &mut Counter) {
    counter.value = counter.value + 1;
}

public(package) fun reset(counter: &mut Counter) { counter.value = 0; }

#[test]
fun test_counter() {
    let mut ctx = tx_context::dummy();
    let mut counter = Counter { id: object::new(&mut ctx), value: 0 };

    increment(&mut counter);
    assert!(counter.value == 1);
    increment(&mut counter);
    assert!(counter.value == 2);
    reset(&mut counter);
    assert!(counter.value == 0);

    unit_test::destroy(counter)
}
