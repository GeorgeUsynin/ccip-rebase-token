// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {RebaseToken} from "src/RebaseToken.sol";
import {Vault} from "src/Vault.sol";
import {IRebaseToken} from "src/interfaces/IRebaseToken.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

contract RebaseTokenTest is Test {
    RebaseToken private rebaseToken;
    Vault private vault;
    uint256 private constant STARTING_BALANCE = 10e18;
    uint256 private constant STARTING_DEPOSIT = 1e18;
    bytes32 private constant MINT_AND_BURN_ROLE = keccak256("MINT_AND_BURN_ROLE");

    address public owner = makeAddr("owner");
    address public user = makeAddr("user");

    function setUp() public {
        vm.startPrank(owner);
        rebaseToken = new RebaseToken();
        vault = new Vault(IRebaseToken(address(rebaseToken)));
        rebaseToken.grantMintAndBurnRole(address(vault));
        vm.stopPrank();
    }

    function _addRewardsToVault(uint256 _rewardAmount) internal {
        (bool success,) = address(vault).call{value: _rewardAmount}("");
    }

    function _depositAmount(uint256 _amount) internal {
        vm.startPrank(user);
        vm.deal(user, _amount);
        vault.deposit{value: _amount}();
        vm.stopPrank();
    }

    function testDepositLinear(uint256 amount) public {
        amount = bound(amount, 1e5, type(uint96).max);
        _depositAmount(amount);

        uint256 startBalance = rebaseToken.balanceOf(user);
        assertEq(startBalance, amount);

        vm.warp(vm.getBlockTimestamp() + 1 hours);
        uint256 middleBalance = rebaseToken.balanceOf(user);
        assertGt(middleBalance, startBalance);

        vm.warp(vm.getBlockTimestamp() + 1 hours);
        uint256 endBalance = rebaseToken.balanceOf(user);
        assertGt(endBalance, middleBalance);

        assertApproxEqAbs(middleBalance - startBalance, endBalance - middleBalance, 1);
    }

    function testRedeemStraightAway(uint256 amount) public {
        amount = bound(amount, 1e5, type(uint96).max);
        _depositAmount(amount);
        assertEq(rebaseToken.balanceOf(user), amount);

        vm.prank(user);
        vault.redeem(type(uint256).max);
        assertEq(rebaseToken.balanceOf(user), 0);
        assertEq(address(user).balance, amount);
    }

    function testRedeemAfterTimePassed(uint256 depositAmount, uint256 time) public {
        time = bound(time, 1000, type(uint32).max);
        depositAmount = bound(depositAmount, 1e5, type(uint96).max);

        _depositAmount(depositAmount);

        vm.warp(vm.getBlockTimestamp() + time);
        uint256 balanceAfterSomeTime = rebaseToken.balanceOf(user);

        uint256 accruedAmount = balanceAfterSomeTime - depositAmount;

        hoax(owner, accruedAmount);
        _addRewardsToVault(accruedAmount);

        vm.prank(user);
        vault.redeem(type(uint256).max);

        uint256 userEthBalance = address(user).balance;

        assertEq(userEthBalance, balanceAfterSomeTime);
        assertGt(userEthBalance, depositAmount);
    }

    function testTransfer(uint256 amount, uint256 amountToSend) public {
        amount = bound(amount, 1e5, type(uint96).max);
        amountToSend = bound(amountToSend, 1e5, amount);

        _depositAmount(amount);

        address user2 = makeAddr("user2");
        uint256 userBalance = rebaseToken.balanceOf(user);
        uint256 user2Balance = rebaseToken.balanceOf(user2);
        assertEq(userBalance, amount);
        assertEq(user2Balance, 0);

        // owner reduces the interest rate
        uint256 reducedInterestRate = 4e10;
        vm.prank(owner);
        rebaseToken.setInterestRate(reducedInterestRate);

        // transfer
        vm.prank(user);
        rebaseToken.transfer(user2, amountToSend);

        // check the user2 interest rate has been inherited ()
        uint256 userInterestRate = rebaseToken.getUserInterestRate(user);
        uint256 user2InterestRate = rebaseToken.getUserInterestRate(user2);
        assertEq(userInterestRate, userInterestRate);
        assertEq(user2InterestRate, userInterestRate);

        // check balances
        uint256 userBalanceAfterTransfer = rebaseToken.balanceOf(user);
        uint256 user2BalanceAfterTransfer = rebaseToken.balanceOf(user2);
        assertEq(userBalanceAfterTransfer, userBalance - amountToSend);
        assertEq(user2BalanceAfterTransfer, amountToSend);
    }

    function testCannotSetInterestRateIfWeAreNotTheOwner(uint256 newInterestRate) public {
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, user));
        rebaseToken.setInterestRate(newInterestRate);
    }

    function testCannotCallMintAndBurn() public {
        uint256 userInterestRate = rebaseToken.getUserInterestRate(user);
        vm.prank(user);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, user, MINT_AND_BURN_ROLE)
        );
        rebaseToken.mint(user, 100, userInterestRate);
        vm.prank(user);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, user, MINT_AND_BURN_ROLE)
        );
        rebaseToken.burn(user, 100);
    }

    function testGetPrincipleAmount(uint256 amount) public {
        amount = bound(amount, 1e5, type(uint96).max);
        _depositAmount(amount);
        assertEq(rebaseToken.getPrincipalBalanceOf(user), amount);

        vm.warp(vm.getBlockTimestamp() + 1 hours);
        assertEq(rebaseToken.getPrincipalBalanceOf(user), amount);
    }

    function testGetRebaseTokenAddress() public view {
        assertEq(vault.getRebaseTokenAddress(), address(rebaseToken));
    }

    function testInterestRateCanOnlyDecrease(uint256 newInterestRate) public {
        uint256 initialInterestRate = rebaseToken.getInterestRate();
        newInterestRate = bound(newInterestRate, initialInterestRate, type(uint96).max);

        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                RebaseToken.RebaseToken_InterestRateCanOnlyDecrease.selector, initialInterestRate, newInterestRate
            )
        );
        rebaseToken.setInterestRate(newInterestRate);

        assertEq(rebaseToken.getInterestRate(), initialInterestRate);
    }
}
