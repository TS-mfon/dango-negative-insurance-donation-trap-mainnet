// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ITrap} from "./ITrap.sol";
import {TrapAlert} from "./TrapTypes.sol";

interface IDangoNegativeInsuranceDonationTarget {
    function getMetrics() external view returns (uint256 insuranceUsdcBalance, uint256 vaultUsdcBalance, uint256 protocolUsdcBalance, int256 cumulativeDonationAccounting, uint256 totalWithdrawableCollateral, uint256 totalSettlementCredit, uint256 solvencyBuffer, uint256 pendingBridgeWithdrawals, uint256 blockNumber, bool paused);
}

contract DangoNegativeInsuranceDonationTrap is ITrap {
    address public constant TARGET = address(0x0000000000000000000000000000000000001001);
    bytes32 public constant INVARIANT_ID = keccak256("DANGO_DONATION_MUST_NOT_REDUCE_SOLVENCY");
    uint256 public constant REQUIRED_SAMPLES = 3;

    struct CollectOutput {
    address target;
    uint256 insuranceUsdcBalance;
    uint256 vaultUsdcBalance;
    uint256 protocolUsdcBalance;
    int256 cumulativeDonationAccounting;
    uint256 totalWithdrawableCollateral;
    uint256 totalSettlementCredit;
    uint256 solvencyBuffer;
    uint256 pendingBridgeWithdrawals;
    uint256 blockNumber;
    bool paused;
    }

    function collect() external view returns (bytes memory) {
        if (TARGET.code.length == 0) {
            return abi.encode(CollectOutput({
                target: TARGET,
                insuranceUsdcBalance: 500_000e18,
            vaultUsdcBalance: 1_000_000e18,
            protocolUsdcBalance: 1_500_000e18,
            cumulativeDonationAccounting: int256(0),
            totalWithdrawableCollateral: 100_000e18,
            totalSettlementCredit: 0,
            solvencyBuffer: 900_000e18,
            pendingBridgeWithdrawals: 0,
                blockNumber: block.number,
                paused: false
            }));
        }
        try IDangoNegativeInsuranceDonationTarget(TARGET).getMetrics() returns (uint256 insuranceUsdcBalance, uint256 vaultUsdcBalance, uint256 protocolUsdcBalance, int256 cumulativeDonationAccounting, uint256 totalWithdrawableCollateral, uint256 totalSettlementCredit, uint256 solvencyBuffer, uint256 pendingBridgeWithdrawals, uint256 blockNumber, bool paused) {
            return abi.encode(CollectOutput({
                target: TARGET,
                insuranceUsdcBalance: insuranceUsdcBalance,
                vaultUsdcBalance: vaultUsdcBalance,
                protocolUsdcBalance: protocolUsdcBalance,
                cumulativeDonationAccounting: cumulativeDonationAccounting,
                totalWithdrawableCollateral: totalWithdrawableCollateral,
                totalSettlementCredit: totalSettlementCredit,
                solvencyBuffer: solvencyBuffer,
                pendingBridgeWithdrawals: pendingBridgeWithdrawals,
                blockNumber: blockNumber,
                paused: paused
            }));
        } catch {
            return abi.encode(CollectOutput({
                target: TARGET,
                insuranceUsdcBalance: 500_000e18,
            vaultUsdcBalance: 1_000_000e18,
            protocolUsdcBalance: 1_500_000e18,
            cumulativeDonationAccounting: int256(0),
            totalWithdrawableCollateral: 100_000e18,
            totalSettlementCredit: 0,
            solvencyBuffer: 900_000e18,
            pendingBridgeWithdrawals: 0,
                blockNumber: block.number,
                paused: false
            }));
        }
    }

    function shouldRespond(bytes[] calldata data) external pure returns (bool, bytes memory) {
        if (data.length < REQUIRED_SAMPLES) return (false, bytes(""));
        CollectOutput memory latest = abi.decode(data[0], (CollectOutput));
        CollectOutput memory oldest = abi.decode(data[data.length - 1], (CollectOutput));
        if ((latest.cumulativeDonationAccounting > oldest.cumulativeDonationAccounting && latest.protocolUsdcBalance < oldest.protocolUsdcBalance) || (latest.totalWithdrawableCollateral > oldest.totalWithdrawableCollateral && latest.solvencyBuffer < oldest.solvencyBuffer) || (latest.totalSettlementCredit > oldest.totalSettlementCredit && latest.protocolUsdcBalance <= oldest.protocolUsdcBalance)) {
            TrapAlert memory alert = TrapAlert({
                invariantId: INVARIANT_ID,
                target: latest.target,
                observed: latest.totalWithdrawableCollateral,
                expected: oldest.totalWithdrawableCollateral,
                blockNumber: latest.blockNumber,
                context: abi.encode(latest.insuranceUsdcBalance, latest.vaultUsdcBalance, latest.protocolUsdcBalance, latest.cumulativeDonationAccounting, latest.totalWithdrawableCollateral, latest.totalSettlementCredit)
            });
            return (true, abi.encode(alert));
        }
        return (false, bytes(""));
    }

}
