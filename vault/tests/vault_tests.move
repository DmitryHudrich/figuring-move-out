#[test_only]
module vault::vault_tests;

use std::unit_test::{assert_eq, destroy};
use sui::{coin, event, sui::SUI, test_scenario::{Self, Scenario}};
use vault::vault::{Self, Vault, Deposited, Withdrawn};

const ALICE: address = @0xA;
const BOB: address = @0xB;

fun setup(): (Scenario, Vault<SUI>) {
    let mut scenario = test_scenario::begin(ALICE);
    vault::create<SUI>(scenario.ctx());
    scenario.next_tx(ALICE);
    let vault = scenario.take_shared<Vault<SUI>>();
    (scenario, vault)
}

fun deposit(vault: &mut Vault<SUI>, amount: u64, scenario: &mut Scenario) {
    let coin = coin::mint_for_testing<SUI>(amount, scenario.ctx());
    vault::deposit(vault, coin, scenario.ctx());
}

fun withdraw(vault: &mut Vault<SUI>, amount: u64, scenario: &mut Scenario) {
    let coin = vault::withdraw(vault, amount, scenario.ctx());
    assert_eq!(coin.value(), amount);
    destroy(coin);
}

fun finish(scenario: Scenario, vault: Vault<SUI>) {
    test_scenario::return_shared(vault);
    scenario.end();
}

#[test]
fun depositor_withdraws_full_balance() {
    let (mut scenario, mut vault) = setup();

    deposit(&mut vault, 100, &mut scenario);
    withdraw(&mut vault, 100, &mut scenario);

    finish(scenario, vault);
}

#[test]
fun deposits_accumulate_across_transactions() {
    let (mut scenario, mut vault) = setup();

    deposit(&mut vault, 100, &mut scenario);
    scenario.next_tx(ALICE);
    deposit(&mut vault, 50, &mut scenario);

    scenario.next_tx(ALICE);
    withdraw(&mut vault, 150, &mut scenario);

    finish(scenario, vault);
}

#[test]
fun balance_can_be_withdrawn_in_parts() {
    let (mut scenario, mut vault) = setup();

    deposit(&mut vault, 100, &mut scenario);
    withdraw(&mut vault, 30, &mut scenario);
    withdraw(&mut vault, 70, &mut scenario);

    finish(scenario, vault);
}

#[test]
fun each_user_withdraws_own_deposit() {
    let (mut scenario, mut vault) = setup();

    deposit(&mut vault, 100, &mut scenario);
    scenario.next_tx(BOB);
    deposit(&mut vault, 40, &mut scenario);

    scenario.next_tx(ALICE);
    withdraw(&mut vault, 100, &mut scenario);
    scenario.next_tx(BOB);
    withdraw(&mut vault, 40, &mut scenario);

    finish(scenario, vault);
}

#[test]
fun deposit_and_withdraw_emit_events() {
    let (mut scenario, mut vault) = setup();

    deposit(&mut vault, 100, &mut scenario);
    assert_eq!(event::events_by_type<Deposited>().length(), 1);

    withdraw(&mut vault, 100, &mut scenario);
    assert_eq!(event::events_by_type<Withdrawn>().length(), 1);

    finish(scenario, vault);
}

#[test, expected_failure(abort_code = vault::EAddressHaventDeposited)]
fun withdraw_without_deposit_aborts() {
    let (mut scenario, mut vault) = setup();

    withdraw(&mut vault, 1, &mut scenario);
    abort
}

#[test, expected_failure(abort_code = vault::EAddressHaventDeposited)]
fun cannot_withdraw_another_users_deposit() {
    let (mut scenario, mut vault) = setup();
    deposit(&mut vault, 100, &mut scenario);

    scenario.next_tx(BOB);
    withdraw(&mut vault, 100, &mut scenario);
    abort
}

#[test, expected_failure(abort_code = vault::ENotEnoughMoney)]
fun withdraw_above_own_balance_aborts() {
    let (mut scenario, mut vault) = setup();
    deposit(&mut vault, 100, &mut scenario);

    // The pool holds enough, but Bob's share of it does not.
    scenario.next_tx(BOB);
    deposit(&mut vault, 40, &mut scenario);
    withdraw(&mut vault, 41, &mut scenario);
    abort
}

#[test, expected_failure(abort_code = vault::ENotEnoughMoney)]
fun cannot_withdraw_same_funds_twice() {
    let (mut scenario, mut vault) = setup();
    deposit(&mut vault, 100, &mut scenario);

    withdraw(&mut vault, 100, &mut scenario);
    withdraw(&mut vault, 1, &mut scenario);
    abort
}
