import type { Address } from "viem";
import { ShieldCheck } from "lucide-react";
import { LuckyTrade9709Abi, LuckyTrade9709Address } from "../contracts";
import { chain, publicClient } from "../lib/chain";
import { DAY, G, P, T, gd, same, who, type Act, type Ctx, type Product, type View } from "../studio/kit";
import { Track } from "../studio/scenes";

const address = LuckyTrade9709Address[chain.id];
const load = (user: Address, at: bigint) => publicClient.readContract({ address: address!, abi: LuckyTrade9709Abi, functionName: "look", args: [user, at], authorizationList: undefined });
type Data = Awaited<ReturnType<typeof load>>;
const sample: Data = { time: T, pages: 1n, count: 3n, sold: 14n, waiting: G(4200), deals: [
  { id: 3n, seller: P(1), buyer: P(2), price: G(4200), at: T - 90000n, state: 2, title: "Used calculator, works fine" },
  { id: 2n, seller: P(3), buyer: P(9), price: G(900), at: T - 4000n, state: 0, title: "Drawing board" },
  { id: 1n, seller: P(4), buyer: P(5), price: G(1500), at: T - 200000n, state: 3, title: "Lab coat, size M" }] };
const STATES = ["For sale", "Paid, waiting", "Handed over", "Done", "Problem", "Refunded", "Taken down", "Split in half"];

function view({ d, me, boss, now }: Ctx<Data>): View {
  const involved = (x: Data["deals"][number]) => same(x.seller, me) || same(x.buyer, me);
  const top = d.deals.find((x) => involved(x) && [1, 2, 4].includes(x.state)) ?? d.deals.find((x) => [1, 2, 4].includes(x.state)) ?? d.deals[0];
  const at = !top ? -1 : [0, 1, 2, 3, 2, 3, 3, 3][top.state];
  const list: Act = { label: "Sell something", done: "Your item is listed", method: "listItem", fields: [{ key: "title", label: "What is it?", kind: "text", hint: "Used calculator, works fine" }, { key: "price", label: "Price (G$)", kind: "gd", hint: "1500" }], args: (f) => [f.text("title"), f.gd("price")] };
  const acts = (x: Data["deals"][number]): (Act | false)[] => {
    const seller = same(x.seller, me), buyer = same(x.buyer, me), a = [x.id] as const, waited = (days: number) => now >= Number(x.at) + days * DAY;
    return [
      x.state === 0 && !seller && { label: "Buy safely", done: "Paid and held safely", method: "buy", args: () => [x.id, x.price], spend: x.price, say: "The seller can’t touch this until you’re happy." },
      x.state === 0 && seller && { label: "Take down", done: "Item taken down", method: "takeDown", args: () => a },
      x.state === 1 && seller && { label: "I handed it over", done: "Marked as handed over", method: "handOver", args: () => a },
      buyer && [1, 2, 4].includes(x.state) && { label: "It’s good, pay seller", done: "Seller paid", method: "allGood", args: () => a, say: "Only tap this when you have the item." },
      x.state === 2 && buyer && { label: "There’s a problem", done: "Problem reported", method: "reportProblem", args: () => a, say: "The money stays held while this is sorted out." },
      x.state === 1 && buyer && waited(3) && { label: "Take my money back", done: "Money returned", method: "buyerTakeBack", args: () => a },
      x.state === 2 && seller && waited(3) && { label: "Collect payment", done: "Payment collected", method: "sellerCollect", args: () => a },
      seller && [1, 2, 4].includes(x.state) && { label: "Refund buyer", done: "Buyer refunded", method: "refund", args: () => a },
      x.state === 4 && boss && !seller && !buyer && { label: "Buyer is right", done: "Buyer refunded", method: "decide", args: () => [x.id, true] },
      x.state === 4 && boss && !seller && !buyer && { label: "Seller is right", done: "Seller paid", method: "decide", args: () => [x.id, false] },
      x.state === 4 && (seller || buyer) && waited(7) && { label: "Split it in half", done: "Split in half", method: "splitIt", args: () => a },
    ];
  };
  return {
    scene: <Track steps={["Listed", "Buyer pays", "Handed over", "Seller paid"].map((label, i) => ({ label, note: i === 0 ? (top?.title ?? "With a price") : i === 1 ? "G$ held in the middle" : i === 2 ? "Buyer checks it" : "Everyone happy", state: i < at || at === 3 ? "done" : i === at ? "now" : "next" }))} />,
    stats: [["Held safely", gd(d.waiting)], ["Trades done", String(d.sold)], ["Items", String(d.count)]],
    title: d.deals.some((x) => involved(x) && [1, 2, 4].includes(x.state)) ? "You have a trade open" : "Sell or buy, safely",
    text: d.deals.some((x) => involved(x) && [1, 2, 4].includes(x.state)) ? "Your next step is on the item below." : "List what you don’t need. Money only moves when the buyer has it.",
    acts: [list],
    list: { title: "On the market", empty: "Nothing listed yet. Put up the first item.", cards: d.deals.map((x) => ({ id: String(x.id), title: x.title, value: gd(x.price), tag: STATES[x.state], tone: x.state === 3 ? "good" : x.state === 4 ? "warn" : undefined, note: "by " + who(x.seller, me), acts: acts(x) })) },
  };
}

export const product: Product<Data> = { address, abi: LuckyTrade9709Abi, icon: ShieldCheck, load, sample, view,
  layout: [["label",["words","picture","scene"]],["tape",["next","extra"]],["tags",["list","stats","how"]]],
  how: [
  "A seller lists an item with a price.",
  "The buyer pays. The G$ is held by this app, not by the seller.",
  "The seller marks it handed over, the buyer says it’s fine, and the seller is paid.",
  "If the buyer goes quiet for 3 days after the handover, the seller can collect. If the seller goes quiet for 3 days, the buyer can take the money back.",
  "A problem goes to the app’s owner to decide. If they don’t, or they’re in the trade, either side can split it after 7 days."
] };
