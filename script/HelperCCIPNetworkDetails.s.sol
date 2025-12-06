// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {CCIPLocalSimulatorFork, Register} from "@chainlink/local/src/ccip/CCIPLocalSimulatorFork.sol";

abstract contract HelperCCIPNetworkDetails {
    CCIPLocalSimulatorFork ccipLocalSimulatorFork;

    constructor() {
        ccipLocalSimulatorFork = new CCIPLocalSimulatorFork();
    }

    function getNetworkDetails(uint256 chainId) public view returns (Register.NetworkDetails memory) {
        return ccipLocalSimulatorFork.getNetworkDetails(chainId);
    }
}
