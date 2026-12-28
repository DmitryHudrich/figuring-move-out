module onchain::onchain;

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
