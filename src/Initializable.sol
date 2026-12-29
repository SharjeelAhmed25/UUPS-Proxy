// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Initializable
/// @notice Minimal initializer pattern for proxy logic contracts.
/// @dev Logic contracts cannot rely on constructors for proxy state, because
///      the constructor runs in the logic contract's own storage context,
///      not the proxy's. Instead an `initialize` function guarded by the
///      `initializer` modifier is called (via delegatecall) right after the
///      proxy is deployed, and it can only ever run once.
abstract contract Initializable {
    bool private _initialized;
    bool private _initializing;

    event Initialized(uint64 version);

    error AlreadyInitialized();
    error NotInitializing();

    /// @notice Guards a function so it can be called only once.
    modifier initializer() {
        if (_initializing || _initialized) revert AlreadyInitialized();
        _initializing = true;
        _initialized = true;
        _;
        _initializing = false;
        emit Initialized(1);
    }

    /// @notice Permanently locks the logic contract itself against
    ///         initialization. Called from the logic contract's constructor,
    ///         so it only affects the logic contract's own storage — the
    ///         proxy's storage (where `initialize` actually runs) is untouched.
    function _disableInitializers() internal {
        if (_initializing) revert NotInitializing();
        if (!_initialized) {
            _initialized = true;
            emit Initialized(type(uint64).max);
        }
    }

    /// @notice Whether this storage context has already been initialized.
    function initialized() public view returns (bool) {
        return _initialized;
    }
}
