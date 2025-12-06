// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {Test} from "forge-std/Test.sol";
import {Derived} from "src/Linearization.sol";
import {console} from "forge-std/console.sol";

contract Deploy is Test {
    Derived derived;

    function setUp() public {
        derived = new Derived();
    }

    function testDeploy() public {
        string memory str = derived.hello();
        console.log("str", str);
    }
}
