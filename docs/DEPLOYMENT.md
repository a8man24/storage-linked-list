# Deployment checklist

## Before deploying

1. `solc --version` reports 0.8.20 or newer.
2. `./scripts/compile.sh` produces `build/AddressLinkedList.abi` and `build/AddressLinkedList.bin`.
3. The ABI exposes `insert`, `insertBatch`, `remove`, `reset`, `next`, `head`, `tail`, `size`, `contains`, `neighbours`, `rankOf`, `snapshot`.
4. Confirm `owner` is the deployer: it is assigned once in the constructor and immutable afterwards.

## Deploy

```bash
solc --bin --abi --optimize -o build src/AddressLinkedList.sol
cast send --create "$(cat build/AddressLinkedList.bin)" --rpc-url "$RPC_URL" --private-key "$DEPLOY_KEY"
```

## After deploying

1. Call `size()` and confirm it returns 0.
2. Insert one address and read `head()` back.
3. Call `next()` on an address that was never inserted; it must revert with `NotListed`.
4. Call `reset()` from a non-owner account; it must revert with `NotOwner`.
5. Record the deployed address and compiler settings in the runbook.

## Operating notes

- `reset` is the only owner-gated call. There is no pause switch and no upgrade path.
- Batches above 64 entries revert with `BadBatchLength`, which keeps block gas predictable.
- Removing an address clears its node, so a later `insert` of the same address starts clean.
