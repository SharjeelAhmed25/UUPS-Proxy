// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {ERC1967Proxy} from "../src/ERC1967Proxy.sol";
import {BoxV1} from "../src/BoxV1.sol";
import {BoxV2} from "../src/BoxV2.sol";

/// @notice Deploys the BoxV1 logic contract behind an ERC1967 (UUPS) proxy,
///         initializes it with the deployer as owner, then upgrades the
///         proxy to BoxV2 to demonstrate the full UUPS flow.
/// @dev Run against a local node:
///      anvil
///      forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 \
///          --private-key <anvil-private-key> --broadcast
contract Deploy is Script {
    function run() external {
        vm.startBroadcast();

        // 1. Deploy V1 logic and the proxy, initializing atomically so the
        //    proxy can never be claimed by someone else first.
        BoxV1 logicV1 = new BoxV1();
        bytes memory initData = abi.encodeCall(BoxV1.initialize, (msg.sender));
        ERC1967Proxy proxy = new ERC1967Proxy(address(logicV1), initData);
        BoxV1 box = BoxV1(address(proxy));

        console.log("BoxV1 logic:  ", address(logicV1));
        console.log("Proxy:        ", address(proxy));
        console.log("Owner:        ", box.owner());
        console.log("Version:      ", box.version());

        box.setValue(42);
        console.log("Value (V1):   ", box.getValue());

        // 2. Upgrade: deploy V2 and point the same proxy at it. State
        //    (owner, value) is preserved because it lives in the proxy.
        BoxV2 logicV2 = new BoxV2();
        box.upgradeToAndCall(address(logicV2), "");
        BoxV2 boxV2 = BoxV2(address(proxy));

        console.log("BoxV2 logic:  ", address(logicV2));
        console.log("Version:      ", boxV2.version());
        console.log("Value kept:   ", boxV2.getValue());

        boxV2.increment();
        console.log("After increment:", boxV2.getValue());

        vm.stopBroadcast();
    }
}
