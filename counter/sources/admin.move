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
    use sui::{coin, test_scenario as ts};
    use std::unit_test::destroy;
    use counter::counter::{Self, Counter};

    let admin = @0xA;
    let mut s = ts::begin(admin);
    init(s.ctx());

    s.next_tx(admin);
    counter::create(s.ctx());

    s.next_tx(admin);
    let cap = s.take_from_sender<AdminCap>();
    let mut counter = s.take_shared<Counter>();

    counter::increment(&mut counter, coin::mint_for_testing<SUI>(100, s.ctx()));
    counter::increment(&mut counter, coin::mint_for_testing<SUI>(100, s.ctx()));

    let money = withdraw(&cap, &mut counter, s.ctx());
    assert!(money.value() == 200);

    destroy(money);
    s.return_to_sender(cap);
    ts::return_shared(counter);
    s.end();
}
