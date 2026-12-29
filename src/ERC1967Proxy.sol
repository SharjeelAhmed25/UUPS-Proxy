// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title ERC1967Proxy
/// @notice Minimal ERC-1967 proxy used with UUPS logic contracts.
/// @dev The proxy holds all state and delegatecalls every call to the
///      implementation address stored in the ERC-1967 implementation slot
///      (a pseudo-random slot, so it never collides with the logic
///      contract's own storage layout). The proxy itself contains no
///      upgrade logic — with UUPS that lives in the implementation, which
///      makes the proxy cheaper to deploy and keeps its bytecode fixed.
contract ERC1967Proxy {
    /// @dev ERC-1967 implementation slot:
    ///      bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1)
    bytes32 internal constant IMPLEMENTATION_SLOT =
        0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    event Upgraded(address indexed implementation);

    error ZeroImplementation();
    error InitializationFailed();

    /// @param implementation_ Address of the first logic contract.
    /// @param data Optional initialization calldata (e.g. `initialize(owner)`)
    ///        delegatecalled into the logic contract immediately, so the
    ///        proxy is never left uninitialized for someone else to claim.
    constructor(address implementation_, bytes memory data) payable {
        if (implementation_ == address(0)) revert ZeroImplementation();

        assembly {
            sstore(IMPLEMENTATION_SLOT, implementation_)
        }
        emit Upgraded(implementation_);

        if (data.length > 0) {
            (bool success, bytes memory returndata) = implementation_.delegatecall(data);
            if (!success) {
                if (returndata.length > 0) {
                    assembly {
                        revert(add(returndata, 0x20), mload(returndata))
                    }
                }
                revert InitializationFailed();
            }
        }
    }

    /// @notice Current implementation the proxy delegatecalls to.
    function implementation() public view returns (address impl) {
        assembly {
            impl := sload(IMPLEMENTATION_SLOT)
        }
    }

    /// @dev Delegate every call to the implementation, preserving
    ///      msg.sender and msg.value, and bubble up return data / reverts.
    fallback() external payable {
        address impl = implementation();
        assembly {
            calldatacopy(0, 0, calldatasize())
            let result := delegatecall(gas(), impl, 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            switch result
            case 0 { revert(0, returndatasize()) }
            default { return(0, returndatasize()) }
        }
    }
}
