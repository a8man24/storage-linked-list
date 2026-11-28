// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title AddressLinkedList
/// @notice Ordered singly linked list of addresses persisted in storage.
/// @dev Addresses are kept in strictly ascending numeric order, so `next`
///      answers never depend on insertion order. address(0) terminates the
///      list and is rejected as an entry.
contract AddressLinkedList {
    /// @notice Storage record for one listed address.
    /// @param next The address that follows this entry, or address(0) at the tail.
    /// @param listed True while the address belongs to the list.
    struct Node {
        address next;
        bool listed;
    }

    /// @notice Largest batch accepted by `insertBatch` and `snapshot`.
    uint256 public constant MAX_BATCH = 64;

    /// @notice Account allowed to call `reset`. Set once at construction.
    address public immutable owner;

    address private _head;
    uint256 private _size;
    mapping(address => Node) private _nodes;

    /// @notice Emitted after an address is spliced into the list.
    event Inserted(address indexed account, address indexed previous, address indexed nextNode);
    /// @notice Emitted after an address is spliced out of the list.
    event Removed(address indexed account, address indexed previous, address indexed nextNode);
    /// @notice Emitted when the owner clears the list.
    event Reset(address indexed operator, uint256 removedCount);

    /// @notice The address is not part of the list.
    error NotListed(address account);
    /// @notice The address is already part of the list.
    error AlreadyListed(address account);
    /// @notice address(0) was supplied where a real account is required.
    error ZeroAddress();
    /// @notice A batch was empty or longer than MAX_BATCH.
    error BadBatchLength(uint256 length);
    /// @notice The caller is not the owner.
    error NotOwner(address caller);

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner(msg.sender);
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    /// @notice Insert one address, keeping ascending order.
    /// @param account Address to add; must be non-zero and not already listed.
    /// @return newSize Length of the list after the insertion.
    function insert(address account) external returns (uint256 newSize) {
        _insert(account);
        return _size;
    }

    /// @notice Insert many addresses in one call.
    /// @dev Duplicates inside the batch revert the whole call.
    /// @param accounts Addresses to add, 1 to MAX_BATCH entries.
    /// @return newSize Length of the list after the batch.
    function insertBatch(address[] calldata accounts) external returns (uint256 newSize) {
        uint256 len = accounts.length;
        if (len == 0 || len > MAX_BATCH) revert BadBatchLength(len);
        for (uint256 i = 0; i < len; ++i) {
            _insert(accounts[i]);
        }
        return _size;
    }

    /// @notice Remove a listed address.
    /// @param account Address to remove; must currently be listed.
    /// @return newSize Length of the list after the removal.
    function remove(address account) external returns (uint256 newSize) {
        (address prev, bool found) = _locate(account);
        if (!found) revert NotListed(account);
        address nxt = _nodes[account].next;
        if (prev == address(0)) {
            _head = nxt;
        } else {
            _nodes[prev].next = nxt;
        }
        delete _nodes[account];
        unchecked {
            --_size;
        }
        emit Removed(account, prev, nxt);
        return _size;
    }

    /// @notice Drop every entry. Owner only, meant for short lists.
    /// @return removedCount Number of entries cleared by the call.
    function reset() external onlyOwner returns (uint256 removedCount) {
        removedCount = _size;
        address cursor = _head;
        while (cursor != address(0)) {
            address nxt = _nodes[cursor].next;
            delete _nodes[cursor];
            cursor = nxt;
        }
        _head = address(0);
        _size = 0;
        emit Reset(msg.sender, removedCount);
    }

    /// @notice Successor of a listed address.
    /// @param account A listed address.
    /// @return The next address in order, or address(0) when `account` is the tail.
    function next(address account) external view returns (address) {
        if (!_nodes[account].listed) revert NotListed(account);
        return _nodes[account].next;
    }

    /// @notice First address in the list.
    /// @return The smallest listed address, or address(0) when empty.
    function head() external view returns (address) {
        return _head;
    }

    /// @notice Last address in the list.
    /// @return The largest listed address, or address(0) when empty.
    function tail() external view returns (address) {
        if (_head == address(0)) return address(0);
        address cursor = _head;
        while (_nodes[cursor].next != address(0)) {
            cursor = _nodes[cursor].next;
        }
        return cursor;
    }

    /// @notice Number of listed addresses.
    /// @return The current list length.
    function size() external view returns (uint256) {
        return _size;
    }

    /// @notice Membership test.
    /// @param account Address to look up.
    /// @return True when the address is currently listed.
    function contains(address account) external view returns (bool) {
        return _nodes[account].listed;
    }

    /// @notice Neighbours of a listed address in one call.
    /// @param account A listed address.
    /// @return prev Address before `account`, or address(0) when it is the head.
    /// @return nxt Address after `account`, or address(0) when it is the tail.
    function neighbours(address account) external view returns (address prev, address nxt) {
        if (!_nodes[account].listed) revert NotListed(account);
        (prev, ) = _locate(account);
        nxt = _nodes[account].next;
    }

    /// @notice Zero-based position of a listed address.
    /// @dev Linear scan; intended for off-chain reads and small lists.
    /// @param account A listed address.
    /// @return rank Position counted from the head.
    function rankOf(address account) external view returns (uint256 rank) {
        if (!_nodes[account].listed) revert NotListed(account);
        address cursor = _head;
        while (cursor != account) {
            cursor = _nodes[cursor].next;
            unchecked {
                ++rank;
            }
        }
    }

    /// @notice Page through the list without mutating state.
    /// @param offset Entries to skip from the head.
    /// @param limit Maximum entries to return; clamped to MAX_BATCH.
    /// @return page Listed addresses starting at `offset`.
    function snapshot(uint256 offset, uint256 limit) external view returns (address[] memory page) {
        uint256 cap = limit > MAX_BATCH ? MAX_BATCH : limit;
        if (cap == 0) return new address[](0);
        address cursor = _head;
        uint256 skipped;
        while (cursor != address(0) && skipped < offset) {
            cursor = _nodes[cursor].next;
            unchecked {
                ++skipped;
            }
        }
        address[] memory buffer = new address[](cap);
        uint256 filled;
        while (cursor != address(0) && filled < cap) {
            buffer[filled] = cursor;
            cursor = _nodes[cursor].next;
            unchecked {
                ++filled;
            }
        }
        page = new address[](filled);
        for (uint256 i = 0; i < filled; ++i) {
            page[i] = buffer[i];
        }
    }

    /// @dev Splice `account` into the list at its ordered position.
    function _insert(address account) private {
        if (account == address(0)) revert ZeroAddress();
        if (_nodes[account].listed) revert AlreadyListed(account);
        address prev = address(0);
        address cursor = _head;
        while (cursor != address(0) && uint160(cursor) < uint160(account)) {
            prev = cursor;
            cursor = _nodes[cursor].next;
        }
        _nodes[account] = Node({next: cursor, listed: true});
        if (prev == address(0)) {
            _head = account;
        } else {
            _nodes[prev].next = account;
        }
        unchecked {
            ++_size;
        }
        emit Inserted(account, prev, cursor);
    }

    /// @dev Walk from the head and report the predecessor of `account`.
    function _locate(address account) private view returns (address prev, bool found) {
        address cursor = _head;
        while (cursor != address(0)) {
            if (cursor == account) {
                found = true;
                return (prev, found);
            }
            prev = cursor;
            cursor = _nodes[cursor].next;
        }
        prev = address(0);
    }
}
