// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {CCIPLocalSimulatorFork, Register} from "@chainlink/local/src/ccip/CCIPLocalSimulatorFork.sol";
import {DevOpsTools} from "foundry-devops/src/DevOpsTools.sol";

abstract contract CodeConstants {
    uint256 public constant ETH_SEPOLIA_CHAIN_ID = 11155111;
    uint256 public constant ARB_SEPOLIA_CHAIN_ID = 421614;
}

contract HelperConfigurePoolConfig is CodeConstants, Script {
    CCIPLocalSimulatorFork ccipLocalSimulatorFork;

    struct ConfigurePoolConfig {
        address localPool;
        uint64 remoteChainSelector;
        address remotePool;
        address remoteTokenAddress;
    }

    constructor() {
        ccipLocalSimulatorFork = new CCIPLocalSimulatorFork();
    }

    function getNetworkDetails(uint256 chainId) public view returns (Register.NetworkDetails memory) {
        return ccipLocalSimulatorFork.getNetworkDetails(chainId);
    }

    function getConfigurePoolConfig(uint256 sourceChainId, uint256 targetChainId)
        public
        view
        returns (ConfigurePoolConfig memory config)
    {
        address localPool = DevOpsTools.get_most_recent_deployment("RebaseTokenPool", sourceChainId);
        uint64 remoteChainSelector = getNetworkDetails(targetChainId).chainSelector;
        address remotePool = DevOpsTools.get_most_recent_deployment("RebaseTokenPool", targetChainId);
        address remoteTokenAddress = DevOpsTools.get_most_recent_deployment("RebaseToken", targetChainId);

        config = ConfigurePoolConfig({
            localPool: localPool,
            remoteChainSelector: remoteChainSelector,
            remotePool: remotePool,
            remoteTokenAddress: remoteTokenAddress
        });
    }
}
