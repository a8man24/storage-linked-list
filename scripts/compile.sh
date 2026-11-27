#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
out="${1:-$root/build}"
mkdir -p "$out"

solc --bin --abi --optimize -o "$out" "$root/src/AddressLinkedList.sol"
echo "artifacts written to $out"
