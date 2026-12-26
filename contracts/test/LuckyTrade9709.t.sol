// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, Actor} from "@goodbuild/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

interface PaymentObserver { function onFixturePayment() external; }

contract CallbackDollar is ERC20 {
    PaymentObserver private observer;
    uint256 public callbacks;

    constructor() ERC20("Test Dollar", "TEST") {}
    function mint(address to, uint256 amount) external { _mint(to, amount); }
    function observe(PaymentObserver next) external { observer = next; }

    function _update(address from, address to, uint256 amount) internal override {
        super._update(from, to, amount);
        PaymentObserver next = observer;
        if (address(next) != address(0)) {
            delete observer;
            ++callbacks;
            next.onFixturePayment();
        }
    }
}

import {LuckyTrade9709} from "../LuckyTrade9709.sol";

contract LuckyTrade9709Test is Test, PaymentObserver {
    CallbackDollar private gd;
    LuckyTrade9709 private app;
    Actor private guest;
    Actor private another;
    bool private nestedBlocked;

    function setUp() public {
        gd = new CallbackDollar();
        app = new LuckyTrade9709(gd, address(this));
        guest = newActor();
        another = newActor();
        gd.mint(address(this), 10000 ether);
        gd.mint(address(guest), 10000 ether);
        gd.approve(address(app), 10000 ether);
        guest.exec(address(app), abi.encodeCall(app.listItem, ("Lab coat", 100 ether)));
    }

    function testExploitUnauthorizedCall() public {
        app.buy(1, 100 ether);
        expectRevert(another, address(app), abi.encodeCall(app.allGood, (1)), "a stranger cannot release the money");
        expectRevert(guest, address(app), abi.encodeCall(app.sellerCollect, (1)), "the seller cannot collect before handing over");
        expectRevert(another, address(app), abi.encodeCall(app.refund, (1)), "a stranger cannot refund");
        assertEq(app.held(), 100 ether, "the money is still held");
    }

    function testExploitReentrancy() public {
        gd.observe(this);
        app.buy(1, 100 ether);
        assertEq(gd.callbacks(), 1, "ERC20 observer ran during payment");
        assertTrue(nestedBlocked, "the nested operation was blocked");
        assertEq(app.held(), 100 ether, "paid once");
    }

    function onFixturePayment() external {
        require(msg.sender == address(gd));
        try app.buy(1, 100 ether) {} catch { nestedBlocked = true; }
    }

    function testOwnerIsTheWalletPassedIn() public {
        assertEq(app.publisher(), address(this), "the wallet passed in is the publisher");
    }

    
}
