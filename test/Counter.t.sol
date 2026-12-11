// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {CommonBase} from "forge-std/Base.sol";
import {StdCheats} from "forge-std/StdCheats.sol";
import {StdUtils} from "forge-std/StdUtils.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Counter} from "../src/Counter.sol";
import {DeployCounter} from "../script/Counter.s.sol";

/*//////////////////////////////////////////////////////////////
                         UNIT + FUZZ TESTS
//////////////////////////////////////////////////////////////*/

contract CounterTest is Test {
    // Events must be re-declared here so vm.expectEmit can compare them.
    event Incremented(address indexed caller, uint256 newCount);
    event Decremented(address indexed caller, uint256 newCount);
    event CounterReset(address indexed caller, uint256 previousCount);

    uint256 internal constant INITIAL_COUNT = 5;

    Counter internal counter;
    address internal owner;
    address internal alice;

    function setUp() public {
        owner = makeAddr("owner"); // makeAddr creates a labelled address
        alice = makeAddr("alice");
        counter = new Counter(INITIAL_COUNT, owner);
        vm.label(address(counter), "Counter"); // nicer names in traces (-vvvv)
    }

    /*----------------------------- constructor -----------------------------*/

    function test_Constructor_SetsInitialState() public {
        assertEq(counter.getCount(), INITIAL_COUNT);
        assertEq(counter.owner(), owner);
        assertEq(counter.MAX_COUNT(), 1_000_000);
    }

    function test_Constructor_RevertsWhenInitialCountAboveMax() public {
        uint256 tooHigh = counter.MAX_COUNT() + 1;
        vm.expectRevert(Counter.Counter__MaxCountExceeded.selector);
        new Counter(tooHigh, owner);
    }

    function test_Constructor_RevertsOnZeroOwner() public {
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableInvalidOwner.selector, address(0)));
        new Counter(0, address(0));
    }

    /*----------------------------- increment -------------------------------*/

    function test_Increment_AddsOne() public {
        counter.increment();
        assertEq(counter.getCount(), INITIAL_COUNT + 1);
    }

    function test_Increment_EmitsEvent() public {
        // (checkTopic1, checkTopic2, checkTopic3, checkData, emitter)
        vm.expectEmit(true, false, false, true, address(counter));
        emit Incremented(address(this), INITIAL_COUNT + 1);
        counter.increment();
    }

    function test_Increment_AnyoneCanCall() public {
        vm.expectEmit(true, false, false, true, address(counter));
        emit Incremented(alice, INITIAL_COUNT + 1);

        vm.prank(alice); // the NEXT call comes from alice
        counter.increment();

        assertEq(counter.getCount(), INITIAL_COUNT + 1);
    }

    function test_Increment_RevertsAtMax() public {
        Counter full = new Counter(counter.MAX_COUNT(), owner);

        vm.expectRevert(Counter.Counter__MaxCountExceeded.selector);
        full.increment();

        assertEq(full.getCount(), full.MAX_COUNT());
    }

    function test_Increment_RevertsAtMax_UsingVmStore() public {
        // Counter inherits Ownable (slot 0 = _owner), so s_count lives in storage slot 1.
        vm.store(address(counter), bytes32(uint256(1)), bytes32(counter.MAX_COUNT()));
        assertEq(counter.getCount(), counter.MAX_COUNT());
        assertEq(uint256(vm.load(address(counter), bytes32(uint256(1)))), counter.MAX_COUNT());

        vm.expectRevert(Counter.Counter__MaxCountExceeded.selector);
        counter.increment();
    }

    /*----------------------------- decrement -------------------------------*/

    function test_Decrement_SubtractsOne() public {
        counter.decrement();
        assertEq(counter.getCount(), INITIAL_COUNT - 1);
    }

    function test_Decrement_EmitsEvent() public {
        vm.expectEmit(true, false, false, true, address(counter));
        emit Decremented(address(this), INITIAL_COUNT - 1);
        counter.decrement();
    }

    function test_Decrement_RevertsAtZero() public {
        Counter empty = new Counter(0, owner);

        vm.expectRevert(Counter.Counter__CannotDecrementBelowZero.selector);
        empty.decrement();
    }

    function test_Decrement_CanReachExactlyZero() public {
        for (uint256 i = 0; i < INITIAL_COUNT; i++) {
            counter.decrement();
        }
        assertEq(counter.getCount(), 0);

        vm.expectRevert(Counter.Counter__CannotDecrementBelowZero.selector);
        counter.decrement();
    }

    /*------------------------------- reset ---------------------------------*/

    function test_Reset_OwnerCanReset() public {
        vm.prank(owner);
        counter.reset();
        assertEq(counter.getCount(), 0);
    }

    function test_Reset_EmitsEvent() public {
        vm.expectEmit(true, false, false, true, address(counter));
        emit CounterReset(owner, INITIAL_COUNT);

        vm.prank(owner);
        counter.reset();
    }

    function test_Reset_RevertsForNonOwner() public {
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        vm.prank(alice);
        counter.reset();

        assertEq(counter.getCount(), INITIAL_COUNT); // nothing changed
    }

    function test_Reset_CounterWorksAfterReset() public {
        vm.prank(owner);
        counter.reset();

        counter.increment();
        assertEq(counter.getCount(), 1);
    }

    /*------------------------------ ownership ------------------------------*/

    function test_TransferOwnership_NewOwnerCanResetOldOwnerCannot() public {
        vm.prank(owner);
        counter.transferOwnership(alice);
        assertEq(counter.owner(), alice);

        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, owner));
        vm.prank(owner);
        counter.reset();

        vm.prank(alice);
        counter.reset();
        assertEq(counter.getCount(), 0);
    }

    function test_RenounceOwnership_NobodyCanResetAfterwards() public {
        vm.prank(owner);
        counter.renounceOwnership();
        assertEq(counter.owner(), address(0));

        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, owner));
        vm.prank(owner);
        counter.reset();
    }

    function test_StartPrank_RunsSeveralCallsAsSameAddress() public {
        vm.startPrank(alice);
        counter.increment();
        counter.increment();
        counter.decrement();
        vm.stopPrank();

        assertEq(counter.getCount(), INITIAL_COUNT + 1);
    }

    /*--------------------------- deployment script -------------------------*/

    function test_DeployScript_DeploysCounter() public {
        DeployCounter deployer = new DeployCounter();
        Counter deployed = deployer.run();

        assertTrue(deployed.owner() != address(0));
        assertEq(deployed.getCount(), vm.envOr("INITIAL_COUNT", uint256(0)));
    }

    /*-------------------------------- gas ----------------------------------*/

    function test_Gas_IncrementStaysUnderLimit() public {
        uint256 gasBefore = gasleft();
        counter.increment();
        uint256 gasUsed = gasBefore - gasleft();

        assertLt(gasUsed, 50_000);
    }

    function test_Gas_DecrementStaysUnderLimit() public {
        uint256 gasBefore = gasleft();
        counter.decrement();
        uint256 gasUsed = gasBefore - gasleft();

        assertLt(gasUsed, 50_000);
    }

    function test_Gas_GetCountIsCheap() public {
        uint256 gasBefore = gasleft();
        counter.getCount();
        uint256 gasUsed = gasBefore - gasleft();

        assertLt(gasUsed, 10_000);
    }

    /*------------------------------- fuzz ----------------------------------*/

    function testFuzz_Constructor_AcceptsAnyValidInitialCount(uint256 seed) public {
        uint256 initial = bound(seed, 0, counter.MAX_COUNT());
        Counter c = new Counter(initial, owner);
        assertEq(c.getCount(), initial);
    }

    function testFuzz_Constructor_RevertsAboveMax(uint256 initial) public {
        vm.assume(initial > counter.MAX_COUNT());
        vm.expectRevert(Counter.Counter__MaxCountExceeded.selector);
        new Counter(initial, owner);
    }

    function testFuzz_Increment_NTimes(uint256 timesSeed) public {
        uint256 times = bound(timesSeed, 0, 100);
        for (uint256 i = 0; i < times; i++) {
            counter.increment();
        }
        assertEq(counter.getCount(), INITIAL_COUNT + times);
    }

    function testFuzz_IncrementThenDecrement_ReturnsToStart(uint256 timesSeed) public {
        uint256 times = bound(timesSeed, 0, 100);
        for (uint256 i = 0; i < times; i++) {
            counter.increment();
        }
        for (uint256 i = 0; i < times; i++) {
            counter.decrement();
        }
        assertEq(counter.getCount(), INITIAL_COUNT);
    }

    function testFuzz_Increment_AnyCallerIsRecordedInEvent(address caller) public {
        vm.expectEmit(true, false, false, true, address(counter));
        emit Incremented(caller, INITIAL_COUNT + 1);

        vm.prank(caller);
        counter.increment();
    }

    function testFuzz_Reset_RevertsForAnyNonOwner(address caller) public {
        vm.assume(caller != owner);

        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, caller));
        vm.prank(caller);
        counter.reset();
    }

    function testFuzz_Reset_AlwaysGivesZero(uint256 seed) public {
        uint256 initial = bound(seed, 0, counter.MAX_COUNT());
        Counter c = new Counter(initial, owner);

        vm.prank(owner);
        c.reset();

        assertEq(c.getCount(), 0);
    }
}

/*//////////////////////////////////////////////////////////////
                          INVARIANT TESTS
//////////////////////////////////////////////////////////////*/

/// @dev The fuzzer calls these functions in random order with random sequences.
///      Each function only makes calls that are valid, and keeps a "ghost" copy of the expected count.
contract CounterHandler is CommonBase, StdCheats, StdUtils {
    Counter public immutable counter;
    address public immutable owner;

    uint256 public ghostCount;
    uint256 public incrementCalls;
    uint256 public decrementCalls;
    uint256 public resetCalls;

    constructor(Counter counter_, address owner_) {
        counter = counter_;
        owner = owner_;
        ghostCount = counter_.getCount();
    }

    function increment() external {
        if (ghostCount >= counter.MAX_COUNT()) return;
        counter.increment();
        ghostCount++;
        incrementCalls++;
    }

    function decrement() external {
        if (ghostCount == 0) return;
        counter.decrement();
        ghostCount--;
        decrementCalls++;
    }

    function reset() external {
        vm.prank(owner);
        counter.reset();
        ghostCount = 0;
        resetCalls++;
    }
}

contract CounterInvariantTest is Test {
    Counter internal counter;
    CounterHandler internal handler;
    address internal owner;

    function setUp() public {
        owner = makeAddr("owner");
        counter = new Counter(0, owner);
        handler = new CounterHandler(counter, owner);

        // Only call the handler, not the Counter directly.
        targetContract(address(handler));
    }

    /// The real count always equals what we expect from the calls the handler made.
    function invariant_CountMatchesGhostCount() public {
        assertEq(counter.getCount(), handler.ghostCount());
    }

    /// The count never goes above MAX_COUNT.
    function invariant_CountNeverAboveMax() public {
        assertLe(counter.getCount(), counter.MAX_COUNT());
    }

    /// Nobody can change the owner during these calls.
    function invariant_OwnerNeverChanges() public {
        assertEq(counter.owner(), owner);
    }

    /// Without resets, count = increments - decrements.
    function invariant_CountEqualsIncrementsMinusDecrementsSinceLastReset() public {
        if (handler.resetCalls() == 0) {
            assertEq(counter.getCount(), handler.incrementCalls() - handler.decrementCalls());
        }
    }
}
