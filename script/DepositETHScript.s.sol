// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {DevOpsTools} from "foundry-devops/src/DevOpsTools.sol";
import {Vault} from "src/Vault.sol";

contract DepositETHScript is Script {
    function run(uint256 amountInWei) public {
        address mostRecentlyDeployedVault = DevOpsTools.get_most_recent_deployment("Vault", block.chainid);

        vm.startBroadcast();
        Vault(payable(mostRecentlyDeployedVault)).deposit{value: amountInWei}();
        vm.stopBroadcast();
    }
}
