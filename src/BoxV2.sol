// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {BoxV1} from "./BoxV1.sol";

/// @title BoxV2
/// @notice Version 2 of the logic contract. Inherits BoxV1 so the storage
///         layout is identical (state in the proxy is preserved across the
///         upgrade) and adds a new `increment` function.
/// @dev Because it inherits the UUPS upgrade function, V2 can itself be
///      upgraded further — an implementation that forgot `upgradeToAndCall`
///      would permanently freeze the proxy.
contract BoxV2 is BoxV1 {
    /// @notice New feature added in V2: increase the stored value by one.
    function increment() external onlyOwner {
        value += 1;
        emit ValueChanged(value);
    }

    function version() public pure override returns (uint256) {
        return 2;
    }
}
