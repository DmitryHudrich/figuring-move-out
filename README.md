# move_vault

An educational collection of small, self-contained examples in the [Move](https://docs.sui.io/concepts/sui-move-concepts) language on [Sui](https://sui.io). More examples will be added over time.

## Examples

| Example | What it shows |
| --- | --- |
| [`counter`](counter) | A paid counter: shared objects, payments in SUI, an admin capability, events and unit tests |
| [`vault`](vault) | A generic coin vault: type parameters, per-user accounting in a `Table`, deposits and withdrawals |
| [`book`](book) | An order book: bids and asks kept in price-time priority in sorted vectors |

Each example is a separate Move package in its own directory.

## Prerequisites

- [Sui CLI](https://docs.sui.io/guides/developer/getting-started/sui-install)
- For publishing: a testnet address with some SUI from the [faucet](https://faucet.sui.io)

## Build and test

Run these inside an example's directory:

```sh
cd counter
sui move build
sui move test
```

## Paid counter

Anyone can create a counter. Anyone can increment it by paying exactly 100 MIST (1 SUI = 10⁹ MIST). The payments collect inside the counter, and the holder of the `AdminCap` can withdraw them.

### Functions

| Function | Who can call it | What it does |
| --- | --- | --- |
| `counter::create` | anyone | Creates a shared `Counter` with value 0 |
| `counter::value` | anyone | Returns the current value |
| `counter::increment` | anyone | Takes 100 MIST, adds 1 and emits `Incremented` |
| `admin::reset` | `AdminCap` holder | Sets the value to 0; collected payments stay |
| `admin::withdraw` | `AdminCap` holder | Returns all collected payments as a `Coin<SUI>` |

### Concepts to look for

- **Shared object:** `Counter` is shared, so any address can use it.
- **Capability pattern:** `init` sends one `AdminCap` to the publisher. Admin functions require a reference to it instead of checking the sender's address.
- **`public(package)` visibility:** `reset` and `withdraw` in `counter.move` can only be called from this package, so outside callers have to go through `admin.move`.
- **Coin and Balance:** the payment arrives as a `Coin<SUI>` and is stored as a `Balance<SUI>`.
- **Events and errors:** `Incremented` is emitted on each increment, and `EWrongPayment` aborts a wrong amount.

The `AdminCap` belongs to whoever published the package and works on **every** counter, including counters created by other addresses.

### Try it on testnet

Publish from the `counter` directory:

```sh
sui client switch --env testnet
sui client publish
```

From the output, save the package ID and the object ID of the `AdminCap`:

```sh
PACKAGE=0x...
ADMIN_CAP=0x...
```

Create a counter, then save its object ID from the output:

```sh
sui client call --package $PACKAGE --module counter --function create

COUNTER=0x...
```

Increment it, splitting the 100 MIST payment off the gas coin:

```sh
sui client ptb \
  --split-coins gas "[100]" \
  --assign payment \
  --move-call $PACKAGE::counter::increment @$COUNTER payment.0
```

Withdraw the payments to your address (publisher only):

```sh
sui client ptb \
  --move-call $PACKAGE::admin::withdraw @$ADMIN_CAP @$COUNTER \
  --assign money \
  --transfer-objects "[money]" @$(sui client active-address)
```

Reset the counter (publisher only):

```sh
sui client call --package $PACKAGE --module admin --function reset \
  --args $ADMIN_CAP $COUNTER
```

## Vault

Anyone can create a vault for any coin type `T`. Anyone can deposit coins of that type into it, and later withdraw up to the amount they deposited. The vault has no admin.

### Functions

| Function | Who can call it | What it does |
| --- | --- | --- |
| `vault::create<T>` | anyone | Creates a shared `Vault<T>` with an empty balance |
| `vault::deposit<T>` | anyone | Takes a `Coin<T>`, credits its value to the sender and emits `Deposited` |
| `vault::withdraw<T>` | depositors | Takes `amount` from the sender's balance, emits `Withdrawn` and returns a `Coin<T>` |

`withdraw` aborts with `EAddressHaventDeposited` if the sender has never deposited, and with `ENotEnoughMoney` if `amount` is more than their balance.

### Concepts to look for

- **Generics and `phantom`:** `Vault<T>` holds one coin type. `T` is `phantom` because no field stores a value of type `T` itself.
- **Pooled funds, separate accounting:** all coins sit in one `Balance<T>`, and a `Table<address, u64>` records how much of it belongs to each address.
- **Sender-based authorization:** unlike the counter's `AdminCap`, access here is decided by `ctx.sender()`.
- **Composability:** `withdraw` returns the coin instead of transferring it, so the caller decides where it goes.

### Try it on testnet

Publish from the `vault` directory:

```sh
sui client switch --env testnet
sui client publish
```

From the output, save the package ID:

```sh
PACKAGE=0x...
```

Create a vault for SUI, then save its object ID from the output:

```sh
sui client call --package $PACKAGE --module vault --function create \
  --type-args 0x2::sui::SUI

VAULT=0x...
```

Deposit 100 MIST, splitting it off the gas coin:

```sh
sui client ptb \
  --split-coins gas "[100]" \
  --assign payment \
  --move-call $PACKAGE::vault::deposit "<0x2::sui::SUI>" @$VAULT payment.0
```

Withdraw it back to your address:

```sh
sui client ptb \
  --move-call $PACKAGE::vault::withdraw "<0x2::sui::SUI>" @$VAULT 100 \
  --assign money \
  --transfer-objects "[money]" @$(sui client active-address)
```

## Order book

Anyone can create a book, and anyone can place bids and asks in it. The example covers only how orders are stored and sorted: it does not match orders, cancel them or move any coins.

### Functions

| Function | Who can call it | What it does |
| --- | --- | --- |
| `book::create_book` | anyone | Creates a shared `Book` with no orders |
| `book::place_bid` | anyone | Inserts a buy order with the given price and size |
| `book::place_ask` | anyone | Inserts a sell order with the given price and size |

### How orders are sorted

The best order on each side is the **last** element of its vector:

| Side | Sorted by price | Best order (last element) |
| --- | --- | --- |
| `bids` | ascending | highest price |
| `asks` | descending | lowest price |

Among orders with the same price, the earlier one is closer to the end, so it has priority.

### Concepts to look for

- **Custom structs in vectors:** `Order` has only `store`, so it lives inside the `Book` object rather than as an object of its own.
- **Ordered insertion:** each new order scans from the end of the vector and is placed with `vector::insert`. The cost grows with the number of orders.
- **Order IDs:** one `next_id` counter numbers both bids and asks, starting at 1.
- **Tests next to the code:** the unit tests are in `sources/book.move` and use `#[test_only]` helpers.

### Try it on testnet

Publish from the `book` directory:

```sh
sui client switch --env testnet
sui client publish
```

From the output, save the package ID:

```sh
PACKAGE=0x...
```

Create a book, then save its object ID from the output:

```sh
sui client call --package $PACKAGE --module book --function create_book

BOOK=0x...
```

Place a bid and an ask, each with a price and a size:

```sh
sui client call --package $PACKAGE --module book --function place_bid \
  --args $BOOK 90 5

sui client call --package $PACKAGE --module book --function place_ask \
  --args $BOOK 110 3
```

Look at the stored orders:

```sh
sui client object $BOOK
```
