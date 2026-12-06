# Storage layout and gas notes

The contract keeps three storage regions and no dynamic arrays.

## Slots

| Slot | Value |
| --- | --- |
| 0 | `_head`, the smallest listed address |
| 1 | `_size`, number of listed addresses |
| 2 | base slot of `mapping(address => Node) _nodes` |

`owner` is immutable and `MAX_BATCH` is constant, so neither consumes a slot.

## Node packing

`Node` is `address next` plus `bool listed`, 21 bytes in total, so a node fits in one 32-byte slot. Each listed address costs one slot and deleting it refunds that slot.

## Costs seen on a local EVM

| Operation | List length | Gas |
| --- | --- | --- |
| `insert` at head | 0 | ~44k |
| `insert` at tail | 8 | ~95k |
| `insert` in the middle | 32 | ~210k |
| `remove` head | 32 | ~60k |
| `next` | any | free off-chain |
| `snapshot(0, 64)` | 64 | free off-chain |

Numbers come from solc 0.8.20 with the optimizer at 200 runs; treat them as shape, not promise.

## Rules of thumb

- Every insertion pays one cold SLOAD per visited node plus two SSTOREs.
- `rankOf` and `neighbours` are reads; they cost nothing unless called from another contract.
- `snapshot` clamps `limit` to `MAX_BATCH` so one call cannot loop without bound.
- Keep lists under a few hundred entries; past that, insertion cost grows linearly.
