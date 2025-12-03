// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {IRouterClient} from "@ccip/contracts/src/v0.8/ccip/interfaces/IRouterClient.sol";
import {Client} from "@ccip/contracts/src/v0.8/ccip/libraries/Client.sol";
import {IERC20} from "@ccip/contracts/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/token/ERC20/IERC20.sol";
import {HelperConfigurePoolConfig} from "script/HelperConfigurePoolConfig.s.sol";
import {Register} from "@chainlink/local/src/ccip/CCIPLocalSimulatorFork.sol";
import {DevOpsTools} from "foundry-devops/src/DevOpsTools.sol";

contract BridgeTokens is Script {
    function run(uint256 targetChainId, address receiverAddress, uint256 amountToSend) public {
        HelperConfigurePoolConfig configurePoolConfig = new HelperConfigurePoolConfig();
        Register.NetworkDetails memory localNetworkDetails = configurePoolConfig.getNetworkDetails(block.chainid);
        Register.NetworkDetails memory remoteNetworkDetails = configurePoolConfig.getNetworkDetails(targetChainId);
        address tokenToSendAddress = DevOpsTools.get_most_recent_deployment("RebaseToken", block.chainid);

        vm.startBroadcast();
        Client.EVMTokenAmount[] memory tokenAmounts = new Client.EVMTokenAmount[](1);
        tokenAmounts[0] = Client.EVMTokenAmount({token: tokenToSendAddress, amount: amountToSend});
        Client.EVM2AnyMessage memory message = Client.EVM2AnyMessage({
            receiver: abi.encode(receiverAddress),
            data: "",
            tokenAmounts: tokenAmounts,
            feeToken: localNetworkDetails.linkAddress,
            extraArgs: Client._argsToBytes(Client.EVMExtraArgsV1({gasLimit: 150_000}))
        });

        uint256 fee =
            IRouterClient(localNetworkDetails.routerAddress).getFee(remoteNetworkDetails.chainSelector, message);
        IERC20(localNetworkDetails.linkAddress).approve(localNetworkDetails.routerAddress, fee);
        IERC20(tokenToSendAddress).approve(localNetworkDetails.routerAddress, amountToSend);

        IRouterClient(localNetworkDetails.routerAddress).ccipSend(remoteNetworkDetails.chainSelector, message);
        vm.stopBroadcast();
    }
}
