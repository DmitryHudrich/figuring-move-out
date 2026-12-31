module book::book;

public struct Order has store {
    id: u64,
    owner: address,
    price: u64,
    size: u64,
}

public struct Book has key {
    id: UID,
    bids: vector<Order>,
    asks: vector<Order>,
    next_id: u64,
}

public fun create_book(ctx: &mut TxContext) {
    sui::transfer::share_object(Book {
        id: object::new(ctx),
        bids: vector[],
        asks: vector[],
        next_id: 0,
    })
}

public fun place_bid(book: &mut Book, price: u64, size: u64, ctx: &mut TxContext) {
    let bids = &mut book.bids;
    let mut i = bids.length();
    while (i > 0 && bids[i - 1].price >= price) {
        i = i - 1;
    };

    bids.insert(
        Order {
            id: book.next_id +1,
            owner: ctx.sender(),
            price,
            size,
        },
        i,
    );

    book.next_id = book.next_id + 1;
}

public fun place_ask(book: &mut Book, price: u64, size: u64, ctx: &mut TxContext) {
    let asks = &mut book.asks;
    let mut i = asks.length();

    while (i > 0 && asks[i - 1].price <= price) {
        i = i - 1;
    };

    asks.insert(
        Order {
            id: book.next_id +1,
            owner: ctx.sender(),
            price,
            size,
        },
        i,
    );

    book.next_id = book.next_id + 1;
}

#[test_only]
use std::unit_test::{assert_eq, destroy};
#[test_only]
use sui::test_scenario;

#[test_only]
fun new_for_testing(ctx: &mut TxContext): Book {
    Book { id: object::new(ctx), bids: vector[], asks: vector[], next_id: 0 }
}

#[test_only]
fun prices(orders: &vector<Order>): vector<u64> {
    orders.map_ref!(|order| order.price)
}

#[test_only]
fun ids(orders: &vector<Order>): vector<u64> {
    orders.map_ref!(|order| order.id)
}

#[test]
fun create_book_shares_an_empty_book() {
    let mut scenario = test_scenario::begin(@0xA);
    create_book(scenario.ctx());

    scenario.next_tx(@0xA);
    let book = scenario.take_shared<Book>();
    assert!(book.bids.is_empty());
    assert!(book.asks.is_empty());
    assert_eq!(book.next_id, 0);

    test_scenario::return_shared(book);
    scenario.end();
}

#[test]
fun bids_are_sorted_by_ascending_price() {
    let ctx = &mut tx_context::dummy();
    let mut book = new_for_testing(ctx);

    book.place_bid(20, 1, ctx);
    book.place_bid(10, 1, ctx);
    book.place_bid(30, 1, ctx);
    book.place_bid(25, 1, ctx);

    assert_eq!(prices(&book.bids), vector[10, 20, 25, 30]);
    assert!(book.asks.is_empty());

    destroy(book);
}

#[test]
fun asks_are_sorted_by_descending_price() {
    let ctx = &mut tx_context::dummy();
    let mut book = new_for_testing(ctx);

    book.place_ask(20, 1, ctx);
    book.place_ask(30, 1, ctx);
    book.place_ask(10, 1, ctx);
    book.place_ask(25, 1, ctx);

    assert_eq!(prices(&book.asks), vector[30, 25, 20, 10]);
    assert!(book.bids.is_empty());

    destroy(book);
}

#[test]
fun earlier_bid_has_priority_at_the_same_price() {
    let ctx = &mut tx_context::dummy();
    let mut book = new_for_testing(ctx);

    book.place_bid(10, 1, ctx);
    book.place_bid(20, 1, ctx);
    book.place_bid(10, 1, ctx);
    book.place_bid(20, 1, ctx);

    assert_eq!(ids(&book.bids), vector[3, 1, 4, 2]);

    destroy(book);
}

#[test]
fun earlier_ask_has_priority_at_the_same_price() {
    let ctx = &mut tx_context::dummy();
    let mut book = new_for_testing(ctx);

    book.place_ask(20, 1, ctx);
    book.place_ask(10, 1, ctx);
    book.place_ask(20, 1, ctx);
    book.place_ask(10, 1, ctx);

    assert_eq!(ids(&book.asks), vector[3, 1, 4, 2]);

    destroy(book);
}

#[test]
fun order_ids_are_shared_between_sides() {
    let ctx = &mut tx_context::dummy();
    let mut book = new_for_testing(ctx);

    book.place_bid(10, 1, ctx);
    book.place_ask(20, 1, ctx);
    book.place_bid(11, 1, ctx);

    assert_eq!(ids(&book.bids), vector[1, 3]);
    assert_eq!(ids(&book.asks), vector[2]);
    assert_eq!(book.next_id, 3);

    destroy(book);
}

#[test]
fun order_keeps_sender_and_size() {
    let mut scenario = test_scenario::begin(@0xA);
    let mut book = new_for_testing(scenario.ctx());
    book.place_bid(10, 5, scenario.ctx());

    scenario.next_tx(@0xB);
    book.place_ask(20, 7, scenario.ctx());

    assert_eq!(book.bids[0].owner, @0xA);
    assert_eq!(book.bids[0].size, 5);
    assert_eq!(book.asks[0].owner, @0xB);
    assert_eq!(book.asks[0].size, 7);

    destroy(book);
    scenario.end();
}
