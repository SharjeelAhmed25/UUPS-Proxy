// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice ERC-1822 proxiable interface: a UUPS logic contract reports the
///         storage slot it expects the proxy to keep its address in.
interface IERC1822Proxiable {
    function proxiableUUID() external view returns (bytes32);
}

/// @title UUPSUpgradeable
/// @notice Minimal UUPS (Universal Upgradeable Proxy Standard, ERC-1822)
///         upgrade logic that lives in the implementation contract itself,
///         instead of in the proxy (as in the Transparent Proxy pattern).
/// @dev The proxy is a dumb ERC-1967 proxy that only delegatecalls. The
///      `upgradeToAndCall` function below runs in the proxy's storage
///      context (via delegatecall), so writing the ERC-1967 implementation
///      slot here repoints the proxy at the new logic contract.
abstract contract UUPSUpgradeable is IERC1822Proxiable {
    /// @dev ERC-1967 implementation slot:
    ///      bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1)
    bytes32 internal constant IMPLEMENTATION_SLOT =
        0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    /// @dev Address of this logic contract, baked in at deployment. When a
    ///      function runs through the proxy, `address(this)` is the proxy,
    ///      so comparing the two tells us how we were called.
    address private immutable __self = address(this);

    event Upgraded(address indexed implementation);

    error NotProxy();
    error CalledThroughProxy();
    error InvalidImplementation(address implementation);
    error UpgradeCallFailed();

    /// @notice The function must be called through the proxy (delegatecall),
    ///         not directly on the logic contract.
    modifier onlyProxy() {
        if (address(this) == __self) revert NotProxy();
        _;
    }

    /// @notice The function must NOT be called through the proxy.
    modifier notDelegated() {
        if (address(this) != __self) revert CalledThroughProxy();
        _;
    }

    /// @notice ERC-1822: the slot this contract expects to be stored in.
    /// @dev Reverts when called through a proxy, so a proxy can never be
    ///      mistaken for a valid UUPS implementation (which would brick it).
    function proxiableUUID() external view override notDelegated returns (bytes32) {
        return IMPLEMENTATION_SLOT;
    }

    /// @notice Upgrade the proxy to a new implementation, optionally calling
    ///         a function on it (e.g. a migration / reinitializer) atomically.
    /// @param newImplementation Address of the new logic contract.
    /// @param data Optional calldata delegatecalled into the new logic
    ///        after the upgrade; pass empty bytes for no call.
    function upgradeToAndCall(address newImplementation, bytes memory data)
        external
        payable
        onlyProxy
    {
        _authorizeUpgrade(newImplementation);

        // The new implementation must be UUPS-compatible: it has to report
        // the ERC-1967 slot from proxiableUUID(). This rejects plain
        // contracts and proxies (which would brick future upgrades).
        if (newImplementation.code.length == 0) {
            revert InvalidImplementation(newImplementation);
        }
        try IERC1822Proxiable(newImplementation).proxiableUUID() returns (bytes32 slot) {
            if (slot != IMPLEMENTATION_SLOT) {
                revert InvalidImplementation(newImplementation);
            }
        } catch {
            revert InvalidImplementation(newImplementation);
        }

        assembly {
            sstore(IMPLEMENTATION_SLOT, newImplementation)
        }
        emit Upgraded(newImplementation);

        if (data.length > 0) {
            (bool success, bytes memory returndata) = newImplementation.delegatecall(data);
            if (!success) {
                if (returndata.length > 0) {
                    assembly {
                        revert(add(returndata, 0x20), mload(returndata))
                    }
                }
                revert UpgradeCallFailed();
            }
        }
    }

    /// @notice Authorization hook: each logic contract decides who may
    ///         upgrade (here: only the owner). Must revert if not allowed.
    function _authorizeUpgrade(address newImplementation) internal virtual;
}
