// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {GoodBuildContext} from "./goodbuild/GoodBuildContext.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

error AlreadySetUp();
error NotForThisWallet();
error CheckTheDetails();
error NotOpenRightNow();
error AlreadyDone();
error NothingToCollect();

abstract contract StudioApp is ReentrancyGuard, GoodBuildContext {
    using SafeERC20 for IERC20;

    IERC20 public immutable gd;
    /// The person this app belongs to: their own wallet, passed in, because GoodBuild's daily contract deploys it.
    address public publisher;
    /// G$ this app holds for people. Never more than its balance.
    uint256 public held;

    event MoneyIn(address indexed from, uint256 amount);
    event MoneyOut(address indexed to, uint256 amount);

    constructor(IERC20 gd_, address publisher_) {
        gd = gd_;
        if (publisher_ != address(0)) _start(publisher_);
    }

    /// Runs only while a pointer to the master is being created: a contract has no code until its creation ends.
    function setUp(address publisher_) external {
        if (address(this).code.length != 0 || publisher_ == address(0)) revert AlreadySetUp();
        _start(publisher_);
    }

    function _start(address publisher_) private {
        publisher = publisher_;
        _begin();
    }

    function _begin() internal virtual {}

    modifier onlyPublisher() {
        if (_msgSender() != publisher) revert NotForThisWallet();
        _;
    }

    function _take(uint256 amount) internal {
        if (amount == 0) revert CheckTheDetails();
        held += amount;
        emit MoneyIn(_msgSender(), amount);
        gd.safeTransferFrom(_msgSender(), address(this), amount);
    }

    function _give(address to, uint256 amount) internal {
        if (amount == 0) return;
        held -= amount;
        emit MoneyOut(to, amount);
        gd.safeTransfer(to, amount);
    }

    function _words(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 96) revert CheckTheDetails();
    }

    /// Longer writing: a page, a pitch, a message.
    function _long(string calldata text) internal pure {
        if (bytes(text).length == 0 || bytes(text).length > 280) revert CheckTheDetails();
    }

    /// Which records a page holds, newest first: the place after its newest one, and how many it has.
    function _page(uint256 count, uint256 back, uint256 size) internal pure returns (uint256 top, uint256 shown) {
        top = back > count / size ? 0 : count - back * size;
        shown = _min(top, size);
    }

    function _pages(uint256 count, uint256 size) internal pure returns (uint256) { return count == 0 ? 1 : (count + size - 1) / size; }

    function _min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }
}

contract LuckyTrade9709 is StudioApp {
    constructor(IERC20 gd_, address publisher_) StudioApp(gd_, publisher_) {}

    error PriceHasChanged();
    error WaitALittleLonger();

    struct Deal { uint256 id; address seller; address buyer; uint256 price; uint256 at; uint8 state; string title; }
    struct Look { uint256 time; uint256 pages; uint256 count; uint256 sold; uint256 waiting; Deal[] deals; }

    // 0 for sale, 1 paid, 2 handed over, 3 done, 4 problem, 5 refunded, 6 taken down, 7 split
    Deal[] private deals;
    uint256 public sold;

    function listItem(string calldata title, uint256 price) external {
        _words(title);
        if (price == 0) revert CheckTheDetails();
        deals.push(Deal(deals.length + 1, _msgSender(), address(0), price, block.timestamp, 0, title));
    }

    function takeDown(uint256 id) external { _step(id, 0, true).state = 6; }

    function buy(uint256 id, uint256 price) external nonReentrant {
        Deal storage deal = _deal(id);
        if (deal.state != 0 || deal.seller == _msgSender()) revert NotOpenRightNow();
        if (deal.price != price) revert PriceHasChanged();
        (deal.buyer, deal.state, deal.at) = (_msgSender(), 1, block.timestamp);
        _take(price);
    }

    function handOver(uint256 id) external {
        Deal storage deal = _step(id, 1, true);
        (deal.state, deal.at) = (2, block.timestamp);
    }

    function allGood(uint256 id) external nonReentrant {
        Deal storage deal = _deal(id);
        if (deal.buyer != _msgSender()) revert NotForThisWallet();
        if (deal.state != 1 && deal.state != 2 && deal.state != 4) revert NotOpenRightNow();
        _finish(deal, deal.seller, 3);
    }

    function sellerCollect(uint256 id) external nonReentrant {
        Deal storage deal = _step(id, 2, true);
        if (block.timestamp < deal.at + 3 days) revert WaitALittleLonger();
        _finish(deal, deal.seller, 3);
    }

    function buyerTakeBack(uint256 id) external nonReentrant {
        Deal storage deal = _step(id, 1, false);
        if (block.timestamp < deal.at + 3 days) revert WaitALittleLonger();
        _finish(deal, deal.buyer, 5);
    }

    function refund(uint256 id) external nonReentrant {
        Deal storage deal = _deal(id);
        if (deal.seller != _msgSender()) revert NotForThisWallet();
        if (deal.state != 1 && deal.state != 2 && deal.state != 4) revert NotOpenRightNow();
        _finish(deal, deal.buyer, 5);
    }

    function reportProblem(uint256 id) external {
        Deal storage deal = _step(id, 2, false);
        (deal.state, deal.at) = (4, block.timestamp);
    }

    function decide(uint256 id, bool buyerIsRight) external onlyPublisher nonReentrant {
        Deal storage deal = _deal(id);
        if (deal.state != 4) revert NotOpenRightNow();
        if (publisher == deal.seller || publisher == deal.buyer) revert NotForThisWallet();
        _finish(deal, buyerIsRight ? deal.buyer : deal.seller, buyerIsRight ? 5 : 3);
    }

    function splitIt(uint256 id) external nonReentrant {
        Deal storage deal = _deal(id);
        if (_msgSender() != deal.seller && _msgSender() != deal.buyer) revert NotForThisWallet();
        if (deal.state != 4 || block.timestamp < deal.at + 7 days) revert WaitALittleLonger();
        deal.state = 7;
        uint256 half = deal.price / 2;
        _give(deal.buyer, half);
        _give(deal.seller, deal.price - half);
    }

    function _finish(Deal storage deal, address to, uint8 state) private {
        deal.state = state;
        if (state == 3) ++sold;
        _give(to, deal.price);
    }

    function _deal(uint256 id) private view returns (Deal storage) {
        if (id == 0 || id > deals.length) revert CheckTheDetails();
        return deals[id - 1];
    }

    function _step(uint256 id, uint8 state, bool bySeller) private view returns (Deal storage deal) {
        deal = _deal(id);
        if (_msgSender() != (bySeller ? deal.seller : deal.buyer)) revert NotForThisWallet();
        if (deal.state != state) revert NotOpenRightNow();
    }

    function look(address, uint256 back) external view returns (Look memory v) {
        (uint256 top, uint256 size) = _page(deals.length, back, 12);
        v = Look(block.timestamp, _pages(deals.length, 12), deals.length, sold, held, new Deal[](size));
        for (uint256 i; i < size; ++i) v.deals[i] = deals[top - 1 - i];
    }
}
