// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {IRouterClient} from "@ccip/contracts/src/v0.8/ccip/interfaces/IRouterClient.sol";
import {Client} from "@ccip/contracts/src/v0.8/ccip/libraries/Client.sol";
import {IERC20} from "@ccip/contracts/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/token/ERC20/IERC20.sol";
import {HelperCCIPNetworkDetails} from "script/HelperCCIPNetworkDetails.s.sol";
import {Register} from "@chainlink/local/src/ccip/CCIPLocalSimulatorFork.sol";
import {DevOpsTools} from "foundry-devops/src/DevOpsTools.sol";

/**
 * @notice Sends RebaseToken to a remote chain using Chainlink CCIP.
 *         LINK is used to pay CCIP messaging fees.
 */
contract BridgeTokens is Script, HelperCCIPNetworkDetails {
    function run(uint256 targetChainId, address receiverAddress, uint256 amountToSend) public {
        // Fetch CCIP configuration for the local (source) chain
        Register.NetworkDetails memory localNetworkDetails = getNetworkDetails(block.chainid);

        // Fetch CCIP configuration for the destination chain
        Register.NetworkDetails memory remoteNetworkDetails = getNetworkDetails(targetChainId);

        // Resolve the most recently deployed RebaseToken on the source chain
        address tokenToSendAddress = DevOpsTools.get_most_recent_deployment("RebaseToken", block.chainid);

        vm.startBroadcast();

        // Specify the token and amount to bridge
        Client.EVMTokenAmount[] memory tokenAmounts = new Client.EVMTokenAmount[](1);

        tokenAmounts[0] = Client.EVMTokenAmount({token: tokenToSendAddress, amount: amountToSend});

        // Construct the CCIP message:
        // - receiver: encoded destination address
        // - data: optional calldata (unused here)
        // - tokenAmounts: ERC20 tokens to transfer
        // - feeToken: LINK token used to pay CCIP fee
        // - extraArgs: execution options (gas limit on destination)
        Client.EVM2AnyMessage memory message = Client.EVM2AnyMessage({
            receiver: abi.encode(receiverAddress),
            data: "",
            tokenAmounts: tokenAmounts,
            feeToken: localNetworkDetails.linkAddress,
            extraArgs: Client._argsToBytes(Client.EVMExtraArgsV1({gasLimit: 150_000}))
        });

        // Query the CCIP router for the required LINK fee
        uint256 fee =
            IRouterClient(localNetworkDetails.routerAddress).getFee(remoteNetworkDetails.chainSelector, message);

        // Approve LINK for CCIP fee payment
        IERC20(localNetworkDetails.linkAddress).approve(localNetworkDetails.routerAddress, fee);

        // Approve tokens to be transferred by the CCIP router
        IERC20(tokenToSendAddress).approve(localNetworkDetails.routerAddress, amountToSend);

        // Send the cross-chain message and token transfer
        IRouterClient(localNetworkDetails.routerAddress).ccipSend(remoteNetworkDetails.chainSelector, message);

        vm.stopBroadcast();
    }
}
