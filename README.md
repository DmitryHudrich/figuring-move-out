# move_vault

An educational collection of small, self-contained examples in the [Move](https://docs.sui.io/concepts/sui-move-concepts) language on [Sui](https://sui.io). More examples will be added over time.

## Examples

| Example | What it shows |
| --- | --- |
| [`counter`](counter) | A paid counter: shared objects, payments in SUI, an admin capability, events and unit tests |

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
