// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "../src/ERC1967Proxy.sol";
import {BoxV1} from "../src/BoxV1.sol";
import {BoxV2} from "../src/BoxV2.sol";
import {Initializable} from "../src/Initializable.sol";
import {UUPSUpgradeable} from "../src/UUPSUpgradeable.sol";

/// @dev A plain contract with no UUPS support: upgrading to it must revert.
contract NotUUPS {
    function hello() external pure returns (string memory) {
        return "hello";
    }
}

contract UUPSProxyTest is Test {
    bytes32 internal constant IMPLEMENTATION_SLOT =
        0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    BoxV1 internal logicV1;
    ERC1967Proxy internal proxy;
    BoxV1 internal box; // proxy viewed through the V1 interface

    address internal owner = makeAddr("owner");
    address internal stranger = makeAddr("stranger");

    function setUp() public {
        logicV1 = new BoxV1();
        bytes memory initData = abi.encodeCall(BoxV1.initialize, (owner));
        proxy = new ERC1967Proxy(address(logicV1), initData);
        box = BoxV1(address(proxy));
    }

    function _upgradeToV2() internal returns (BoxV2) {
        BoxV2 logicV2 = new BoxV2();
        vm.prank(owner);
        box.upgradeToAndCall(address(logicV2), "");
        return BoxV2(address(proxy));
    }

    // ------------------------------------------------------------- setup

    function testInitializeSetsOwnerThroughProxy() public view {
        assertEq(box.owner(), owner);
        assertEq(box.version(), 1);
        assertEq(proxy.implementation(), address(logicV1));
    }

    function testImplementationStoredInERC1967Slot() public view {
        bytes32 slotValue = vm.load(address(proxy), IMPLEMENTATION_SLOT);
        assertEq(address(uint160(uint256(slotValue))), address(logicV1));
    }

    function testInitializeOnlyOnce() public {
        vm.expectRevert(Initializable.AlreadyInitialized.selector);
        box.initialize(stranger);
        assertEq(box.owner(), owner);
    }

    function testDirectLogicInitializeBlocked() public {
        // The bare logic contract locked itself in its constructor.
        vm.expectRevert(Initializable.AlreadyInitialized.selector);
        logicV1.initialize(stranger);
    }

    function testProxyRejectsZeroImplementation() public {
        vm.expectRevert(ERC1967Proxy.ZeroImplementation.selector);
        new ERC1967Proxy(address(0), "");
    }

    // ------------------------------------------------------------- usage

    function testOwnerCanSetValueThroughProxy() public {
        vm.prank(owner);
        box.setValue(42);
        assertEq(box.getValue(), 42);
        // State lives in the proxy, not in the logic contract.
        assertEq(logicV1.getValue(), 0);
    }

    function testNonOwnerCannotSetValue() public {
        vm.prank(stranger);
        vm.expectRevert(BoxV1.NotOwner.selector);
        box.setValue(42);
    }

    // ----------------------------------------------------------- upgrade

    function testUpgradePreservesStorageAndAddsFeature() public {
        vm.prank(owner);
        box.setValue(42);

        BoxV2 boxV2 = _upgradeToV2();

        // Same proxy address, same state, new code.
        assertEq(boxV2.owner(), owner);
        assertEq(boxV2.getValue(), 42);
        assertEq(boxV2.version(), 2);
        assertTrue(proxy.implementation() != address(logicV1));

        // New V2 feature works on the preserved state.
        vm.prank(owner);
        boxV2.increment();
        assertEq(boxV2.getValue(), 43);
    }

    function testUpgradeWithCallData() public {
        BoxV2 logicV2 = new BoxV2();
        bytes memory data = abi.encodeCall(BoxV1.setValue, (100));

        vm.prank(owner);
        box.upgradeToAndCall(address(logicV2), data);

        assertEq(BoxV2(address(proxy)).getValue(), 100);
        assertEq(BoxV2(address(proxy)).version(), 2);
    }

    function testOnlyOwnerCanUpgrade() public {
        BoxV2 logicV2 = new BoxV2();
        vm.prank(stranger);
        vm.expectRevert(BoxV1.NotOwner.selector);
        box.upgradeToAndCall(address(logicV2), "");
        assertEq(proxy.implementation(), address(logicV1));
    }

    function testUpgradeToZeroAddressReverts() public {
        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                UUPSUpgradeable.InvalidImplementation.selector, address(0)
            )
        );
        box.upgradeToAndCall(address(0), "");
    }

    function testUpgradeToNonUUPSReverts() public {
        NotUUPS notUUPS = new NotUUPS();
        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                UUPSUpgradeable.InvalidImplementation.selector, address(notUUPS)
            )
        );
        box.upgradeToAndCall(address(notUUPS), "");
        assertEq(proxy.implementation(), address(logicV1));
    }

    function testUpgradeDirectlyOnLogicReverts() public {
        BoxV2 logicV2 = new BoxV2();
        vm.expectRevert(UUPSUpgradeable.NotProxy.selector);
        logicV1.upgradeToAndCall(address(logicV2), "");
    }

    function testProxiableUUID() public {
        // Logic contract reports the ERC-1967 slot...
        assertEq(logicV1.proxiableUUID(), IMPLEMENTATION_SLOT);
        // ...but through the proxy it reverts, so the proxy itself can
        // never be used as an implementation.
        vm.expectRevert(UUPSUpgradeable.CalledThroughProxy.selector);
        box.proxiableUUID();
    }
}
