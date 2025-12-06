// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {RateLimiter} from "@ccip/contracts/src/v0.8/ccip/libraries/RateLimiter.sol";
import {TokenPool} from "@ccip/contracts/src/v0.8/ccip/pools/TokenPool.sol";
import {HelperConfigurePoolConfig} from "script/HelperConfigurePoolConfig.s.sol";

/**
 * @notice Configures cross-chain connectivity for a TokenPool.
 *         Adds a remote chain + token pool pair and applies
 *         inbound and outbound rate limiter settings.
 */
contract ConfigurePool is Script {
    function run(
        uint256 targetChainId,
        // Outbound rate limiter settings (this chain -> remote chain)
        bool outboundRateLimiterIsEnabled,
        uint128 outboundRateLimiterCapacity,
        uint128 outboundRateLimiterRate,
        // Inbound rate limiter settings (remote chain -> this chain)
        bool inboundRateLimiterIsEnabled,
        uint128 inboundRateLimiterCapacity,
        uint128 inboundRateLimiterRate
    ) public {
        // Helper used to resolve pool, token, and chain selector
        // for the given (local chain -> target chain) pair
        HelperConfigurePoolConfig configurePoolConfig = new HelperConfigurePoolConfig();

        HelperConfigurePoolConfig.ConfigurePoolConfig memory config =
            configurePoolConfig.getConfigurePoolConfig(block.chainid, targetChainId);

        vm.startBroadcast();

        // Encode remote pool address as bytes[]
        // (TokenPool allows multiple remote pools per chain)
        bytes[] memory remotePoolAddresses = new bytes[](1);
        remotePoolAddresses[0] = abi.encode(config.remotePool);

        // Define which remote chain to add and how it behaves
        TokenPool.ChainUpdate[] memory chainsToAdd = new TokenPool.ChainUpdate[](1);

        chainsToAdd[0] = TokenPool.ChainUpdate({
            // CCIP chain selector for the remote chain
            remoteChainSelector: config.remoteChainSelector,
            // Remote pool(s) allowed to handle this token
            remotePoolAddresses: remotePoolAddresses,
            // Remote token address paired with this local token
            remoteTokenAddress: abi.encode(config.remoteTokenAddress),
            // Limits token flow from this chain to the remote chain
            outboundRateLimiterConfig: RateLimiter.Config({
                isEnabled: outboundRateLimiterIsEnabled,
                capacity: outboundRateLimiterCapacity,
                rate: outboundRateLimiterRate
            }),
            // Limits token flow from the remote chain back to this chain
            inboundRateLimiterConfig: RateLimiter.Config({
                isEnabled: inboundRateLimiterIsEnabled,
                capacity: inboundRateLimiterCapacity,
                rate: inboundRateLimiterRate
            })
        });

        // Apply chain updates:
        // - First argument: chains to remove (none here)
        // - Second argument: chains to add or update
        TokenPool(config.localPool).applyChainUpdates(new uint64[](0), chainsToAdd);

        vm.stopBroadcast();
    }
}
