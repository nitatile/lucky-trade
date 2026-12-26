
export function Track({ steps }: { steps: { label: string; note?: string; state: "done" | "now" | "next" }[] }) {
  const tall = steps.length * 62 + 8;
  const at = (i: number) => ({ x: i % 2 ? 82 : 42, y: i * 62 + 34 });
  return <svg viewBox={"0 0 320 " + tall} width="360" role="img" aria-label={steps.map((s) => s.label + ", " + s.state).join("; ")}>
    {steps.slice(1).map((s, i) => { const a = at(i), b = at(i + 1);
      return <path key={i} d={"M" + a.x + " " + a.y + " C" + a.x + " " + (a.y + 38) + " " + b.x + " " + (b.y - 38) + " " + b.x + " " + b.y} fill="none"
        stroke="var(--accent)" strokeWidth="9" strokeLinecap="round" opacity={s.state === "next" ? .18 : 1} />; })}
    {steps.map((s, i) => { const { x, y } = at(i); return <g key={i}>
      {s.state === "now" && <circle cx={x} cy={y} r="24" fill="var(--spark)" opacity=".5" className="pulse" />}
      <circle cx={x} cy={y} r="18" fill={s.state === "next" ? "var(--panel)" : "var(--accent)"} stroke="var(--accent)" strokeWidth="3" />
      {s.state === "done" ? <path d={"M" + (x - 7) + " " + y + "l5 6 10-11"} fill="none" stroke="var(--on)" strokeWidth="3.5" strokeLinecap="round" strokeLinejoin="round" />
        : <text x={x} y={y + 5} textAnchor="middle" fontSize="14" fontWeight="800" fill={s.state === "next" ? "var(--link)" : "var(--on)"}>{i + 1}</text>}
      <text x="116" y={y - 1} fontSize="15" fontWeight="750" fill="var(--ink)">{s.label.slice(0, 25)}</text>
      {s.note && <text x="116" y={y + 16} fontSize="12" fill="var(--muted)">{s.note.slice(0, 34)}</text>}
    </g>; })}
  </svg>;
}
