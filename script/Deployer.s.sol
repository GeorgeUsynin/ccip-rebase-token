// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {Vault} from "src/Vault.sol";
import {IRebaseToken} from "src/interfaces/IRebaseToken.sol";
import {RebaseToken} from "src/RebaseToken.sol";
import {RebaseTokenPool} from "src/RebaseTokenPool.sol";

import {Register} from "@chainlink/local/src/ccip/CCIPLocalSimulatorFork.sol";
import {RegistryModuleOwnerCustom} from "@ccip/contracts/src/v0.8/ccip/tokenAdminRegistry/RegistryModuleOwnerCustom.sol";
import {TokenAdminRegistry} from "@ccip/contracts/src/v0.8/ccip/tokenAdminRegistry/TokenAdminRegistry.sol";
import {IERC20} from "@ccip/contracts/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/token/ERC20/IERC20.sol";

import {DevOpsTools} from "foundry-devops/src/DevOpsTools.sol";
import {HelperCCIPNetworkDetails} from "script/HelperCCIPNetworkDetails.s.sol";

/**
 * @notice Deploys RebaseToken, its CCIP TokenPool,
 *         and registers both in the Chainlink TokenAdminRegistry.
 */
contract TokenAndPoolDeployer is Script, HelperCCIPNetworkDetails {
    function run() public returns (RebaseToken rebaseToken, RebaseTokenPool rebaseTokenPool) {
        // 1. Fetch CCIP network configuration for the current chain
        //    (router, RMN proxy, registry addresses, etc.)
        Register.NetworkDetails memory networkDetails = getNetworkDetails(block.chainid);

        vm.startBroadcast();

        // 2. Deploy the rebase ERC20 token
        rebaseToken = new RebaseToken();

        // 3. Deploy the token pool used by CCIP for cross-chain transfers
        //    - token:   underlying ERC20
        //    - allowlist: empty means no source/destination filtering
        //    - rmnProxy: risk management network
        //    - router:   CCIP router
        rebaseTokenPool = new RebaseTokenPool(
            IERC20(address(rebaseToken)), new address[](0), networkDetails.rmnProxyAddress, networkDetails.routerAddress
        );

        // Allow the pool to mint/burn tokens during CCIP operations
        rebaseToken.grantMintAndBurnRole(address(rebaseTokenPool));

        // 4. Register the deployer as token admin via owner module
        //    (required before interacting with TokenAdminRegistry)
        RegistryModuleOwnerCustom(networkDetails.registryModuleOwnerCustomAddress).registerAdminViaOwner(
            address(rebaseToken)
        );

        // 5. Accept the admin role in the TokenAdminRegistry
        TokenAdminRegistry(networkDetails.tokenAdminRegistryAddress).acceptAdminRole(address(rebaseToken));

        // 6. Link the token to its pool inside the registry
        //    This enables CCIP transfers for the token
        TokenAdminRegistry(networkDetails.tokenAdminRegistryAddress).setPool(
            address(rebaseToken), address(rebaseTokenPool)
        );

        vm.stopBroadcast();
    }
}

/**
 * @notice Deploys Vault and grants it permission
 *         to mint and burn RebaseToken.
 */
contract VaultDeployer is Script {
    function run() public returns (Vault vault) {
        // Retrieve last deployed RebaseToken address on this chain
        address mostRecentlyDeployedRebaseToken = DevOpsTools.get_most_recent_deployment("RebaseToken", block.chainid);

        vm.startBroadcast();

        // 1. Deploy vault, pointing it to the RebaseToken
        vault = new Vault(IRebaseToken(mostRecentlyDeployedRebaseToken));

        // 2. Grant vault permission to mint/burn tokens
        //    (used for deposits, withdrawals, or yield logic)
        IRebaseToken(mostRecentlyDeployedRebaseToken).grantMintAndBurnRole(address(vault));

        vm.stopBroadcast();
    }
}
