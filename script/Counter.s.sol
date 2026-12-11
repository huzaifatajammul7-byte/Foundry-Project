// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Counter} from "../src/Counter.sol";

/// @notice Deploys Counter on any network (local, Anvil, Sepolia).
/// @dev The signer is NOT in this file. You pass it on the command line with
///      --account <keystore name> or --private-key <key>.
///
///      Optional environment variables:
///        INITIAL_COUNT  starting value of the counter (default 0)
///        COUNTER_OWNER  owner address (default: the account that signs the deployment)
contract DeployCounter is Script {
    function run() external returns (Counter counter) {
        uint256 initialCount = vm.envOr("INITIAL_COUNT", uint256(0));
        address configuredOwner = vm.envOr("COUNTER_OWNER", address(0));

        vm.startBroadcast();

        // Inside a broadcast, msg.sender (as seen through readCallers) is the account that signs.
        (, address deployer,) = vm.readCallers();
        address owner = configuredOwner == address(0) ? deployer : configuredOwner;

        counter = new Counter(initialCount, owner);

        vm.stopBroadcast();

        console2.log("Chain id:", block.chainid);
        console2.log("Counter deployed at:", address(counter));
        console2.log("Owner:", owner);
        console2.log("Initial count:", initialCount);
    }
}
