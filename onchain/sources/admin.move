module onchain::admin;

public struct AdminCap has key {
    id: UID,
}

fun init(ctx: &mut TxContext) {
    transfer::transfer(AdminCap { id: object::new(ctx) }, ctx.sender());
}

public fun reset(_: &AdminCap, counter: &mut onchain::onchain::Counter) {
    onchain::onchain::reset(counter)
}

#[test]
fun admin_can_reset() {
    use onchain::onchain::{Self, Counter};
    use sui::test_scenario as ts;

    let admin = @0xA;
    let user = @0xB;

    let mut s = ts::begin(admin);
    init(s.ctx());

    s.next_tx(admin);
    onchain::create(s.ctx());

    s.next_tx(user);
    let mut counter = s.take_shared<Counter>();
    onchain::increment(&mut counter);
    assert!(counter.value() == 1);
    ts::return_shared(counter);

    s.next_tx(admin);
    let cap = s.take_from_sender<AdminCap>();
    let mut counter = s.take_shared<Counter>();
    reset(&cap, &mut counter);
    assert!(counter.value() == 0);

    s.return_to_sender(cap);
    ts::return_shared(counter);
    s.end();
}
