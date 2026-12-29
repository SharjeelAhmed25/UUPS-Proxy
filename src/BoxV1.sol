// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "./Initializable.sol";
import {UUPSUpgradeable} from "./UUPSUpgradeable.sol";

/// @title BoxV1
/// @notice Version 1 of the UUPS logic contract: a simple box holding a
///         value, owned by an account that alone can change the value and
///         authorize upgrades.
/// @dev All state (`value`, `owner`) actually lives in the proxy's storage;
///      this contract only provides the code. Storage layout must stay
///      append-only across versions so upgrades never corrupt state.
contract BoxV1 is Initializable, UUPSUpgradeable {
    uint256 public value;
    address public owner;

    event ValueChanged(uint256 newValue);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    error NotOwner();
    error ZeroAddress();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    /// @dev Lock the logic contract itself: nobody can initialize (and take
    ///      ownership of) the bare implementation. The proxy's storage is
    ///      separate, so `initialize` through the proxy still works once.
    constructor() {
        _disableInitializers();
    }

    /// @notice One-time initializer, called through the proxy at deployment
    ///         (constructors cannot set proxy state).
    function initialize(address initialOwner) external initializer {
        if (initialOwner == address(0)) revert ZeroAddress();
        owner = initialOwner;
        emit OwnershipTransferred(address(0), initialOwner);
    }

    function setValue(uint256 newValue) external onlyOwner {
        value = newValue;
        emit ValueChanged(newValue);
    }

    function getValue() external view returns (uint256) {
        return value;
    }

    function version() public pure virtual returns (uint256) {
        return 1;
    }

    /// @dev UUPS hook: only the owner may upgrade the proxy.
    function _authorizeUpgrade(address) internal override onlyOwner {}
}
