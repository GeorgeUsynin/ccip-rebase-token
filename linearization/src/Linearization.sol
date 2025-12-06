// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {console} from "forge-std/console.sol";

contract Base1 {
    constructor(string memory _b1) {
        console.log("Base1", _b1);
    }

    function hello() public virtual returns (string memory) {
        return "Hello from Base1";
    }
}

abstract contract Base2 is Base1 {
    constructor(string memory _b2) {
        console.log("Base2", _b2);
    }

    function hello() public virtual override returns (string memory) {
        return "Hello from Base2";
    }
}

contract Derived is Base1, Base2 {
    constructor() Base1("B1") Base2("B2") {
        console.log("Derived");
    }

    function hello() public override(Base1, Base2) returns (string memory) {
        return super.hello();
    }
}
