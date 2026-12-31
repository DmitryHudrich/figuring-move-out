module vault::vault;

use sui::{balance::Balance, coin::Coin, table::{Self, Table}};

#[error]
const EAddressHaventDeposited: vector<u8> = b"Address hasn't deposited";

#[error]
const ENotEnoughMoney: vector<u8> = b"Address doesn't have enough money on his balance";

public struct Deposited has copy, drop {
    user: address,
    amount: u64,
}

public struct Withdrawn has copy, drop {
    user: address,
    amount: u64,
}

public struct Vault<phantom T> has key {
    id: UID,
    bank: Balance<T>,
    accounting: Table<address, u64>,
}

public fun create<T>(ctx: &mut TxContext) {
    transfer::share_object(Vault<T> {
        id: object::new(ctx),
        bank: sui::balance::zero(),
        accounting: table::new(ctx),
    })
}

public fun deposit<T>(vault: &mut Vault<T>, coin: Coin<T>, ctx: &TxContext) {
    let money = coin.into_balance();
    let deposit_amount = money.value();
    vault.bank.join(money);

    let addr = ctx.sender();

    if (vault.accounting.contains(addr)) {
        let bal = vault.accounting.borrow_mut(addr);
        *bal = *bal + deposit_amount;
    } else {
        vault.accounting.add(addr, deposit_amount)
    };

    sui::event::emit(Deposited { user: addr, amount: deposit_amount })
}

public fun withdraw<T>(vault: &mut Vault<T>, amount: u64, ctx: &mut TxContext): Coin<T> {
    assert!(vault.accounting.contains(ctx.sender()), EAddressHaventDeposited);
    let user_balance = vault.accounting.borrow_mut(ctx.sender());

    assert!(*user_balance >= amount, ENotEnoughMoney);

    *user_balance = *user_balance - amount;

    sui::event::emit(Withdrawn { user: ctx.sender(), amount: amount });

    vault.bank.split(amount).into_coin(ctx)
}
