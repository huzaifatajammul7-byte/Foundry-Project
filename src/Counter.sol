// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title Counter
/// @notice A simple counter. Anyone can increment or decrement it, only the owner can reset it.
/// @dev The count can never go below 0 or above MAX_COUNT.
contract Counter is Ownable {
    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @notice decrement() was called while the count is 0.
    error Counter__CannotDecrementBelowZero();
    /// @notice The count would go above MAX_COUNT.
    error Counter__MaxCountExceeded();

    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/

    /// @notice Emitted after every increment.
    event Incremented(address indexed caller, uint256 newCount);
    /// @notice Emitted after every decrement.
    event Decremented(address indexed caller, uint256 newCount);
    /// @notice Emitted when the owner resets the count to 0.
    event CounterReset(address indexed caller, uint256 previousCount);

    /*//////////////////////////////////////////////////////////////
                            STATE VARIABLES
    //////////////////////////////////////////////////////////////*/

    /// @notice The highest value the counter is allowed to reach.
    uint256 public constant MAX_COUNT = 1_000_000;

    uint256 private s_count;

    /*//////////////////////////////////////////////////////////////
                              CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @param initialCount Starting value (must be <= MAX_COUNT).
    /// @param initialOwner Address allowed to call reset(). OpenZeppelin rejects address(0).
    constructor(uint256 initialCount, address initialOwner) Ownable(initialOwner) {
        if (initialCount > MAX_COUNT) revert Counter__MaxCountExceeded();
        s_count = initialCount;
    }

    /*//////////////////////////////////////////////////////////////
                           EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /// @notice Adds 1 to the count.
    function increment() external {
        uint256 newCount = s_count + 1;
        if (newCount > MAX_COUNT) revert Counter__MaxCountExceeded();

        s_count = newCount;
        emit Incremented(msg.sender, newCount);
    }

    /// @notice Subtracts 1 from the count.
    function decrement() external {
        uint256 current = s_count;
        if (current == 0) revert Counter__CannotDecrementBelowZero();

        // Safe: we just checked that current > 0.
        uint256 newCount;
        unchecked {
            newCount = current - 1;
        }

        s_count = newCount;
        emit Decremented(msg.sender, newCount);
    }

    /// @notice Sets the count back to 0. Only the owner can do this.
    function reset() external onlyOwner {
        uint256 previousCount = s_count;
        s_count = 0;
        emit CounterReset(msg.sender, previousCount);
    }

    /*//////////////////////////////////////////////////////////////
                               VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /// @notice Returns the current count.
    function getCount() external view returns (uint256) {
        return s_count;
    }
}
