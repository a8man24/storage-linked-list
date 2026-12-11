# storage-linked-list

Ordered linked list of addresses that lives in contract storage. Insert an address and the contract keeps the list sorted by numeric value, so `next` answers never depend on insertion order.

```bash
solc --bin --abi --optimize -o build src/AddressLinkedList.sol
```

Built for solc 0.8.20 or newer. No imports, no framework, no dependencies.

## How it works

Every listed address maps to `Node { address next; bool listed; }`. The head occupies a single storage slot and `address(0)` marks the tail. Insertion walks from the head to the first entry larger than the candidate, splices the node in, and emits `Inserted`. Removal finds the predecessor, relinks it, and deletes the node slot.

## API

| Function | Mutates | Notes |
| --- | --- | --- |
| `insert(address)` | yes | Reverts on zero address or duplicate |
| `insertBatch(address[])` | yes | 1 to 64 entries, all or nothing |
| `remove(address)` | yes | Reverts when the address is not listed |
| `reset()` | yes | Owner only, clears every node |
| `next(address)` | no | Reverts for unlisted addresses |
| `head()` / `tail()` | no | `address(0)` when the list is empty |
| `size()` / `contains(address)` | no | Constant time |
| `neighbours(address)` | no | Predecessor and successor in one call |
| `rankOf(address)` | no | Linear scan, position is zero based |
| `snapshot(offset, limit)` | no | Paged read, limit clamped to 64 |

## Example

```solidity
AddressLinkedList list = new AddressLinkedList();
list.insert(address(0xAA));
list.insert(address(0x10));
list.insert(address(0x50));

list.head();        // 0x10
list.next(0x10);    // 0x50
list.next(0x50);    // 0xAA
list.next(0xAA);    // address(0)
list.rankOf(0x50);  // 1
list.tail();        // 0xAA
```

## Costs

Insertion is O(n) in list length: one cold SLOAD per visited node plus two SSTOREs. A 32-entry list still inserts under roughly 250k gas on a cold slot. `docs/GAS_AND_STORAGE.md` has the slot layout and the measured table, `docs/DEPLOYMENT.md` has the deploy and verification checklist.

## Build and checks

```bash
./scripts/compile.sh                       # writes build/ artifacts
solc --bin --abi src/AddressLinkedList.sol # single-file compile
```

There is no test harness on purpose. The contract is small enough to exercise from a console, and the single source file compiles standalone with any solc 0.8.20 or newer.

## Limitations

- Ordering is fixed to ascending numeric value; there is no custom comparator.
- `remove` and `rankOf` walk the list, so both are linear in the number of entries.
- `reset` is owner only and unbounded in cost; it is meant for short lists.
- `address(0)` cannot be inserted because it terminates the list.
- Read helpers are view functions only; nothing is cached between calls.

## License

MIT. See `LICENSE`.
