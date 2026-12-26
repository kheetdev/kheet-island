# caelestia: read for the design, not for the code

The Overview tab's cards follow the shape of [caelestia](https://github.com/caelestia-kde/caelestia)'s
dashboard. caelestia is **GPL-3.0-or-later**; Kheet Island is not. So caelestia was read the way you
read a magazine: for the arrangement, the proportions and the ideas, with our own lines written
afterwards. No file was copied, and no file was translated line by line with the names changed —
that is a derivative work whatever the identifiers say, and it would put this repository under
GPL-3.0 too.

Read at commit `b5bc04ba86df9185e64a5db0cdfc94605a4adca7` (2026-12-24), the tip of `main` at the
time. Nothing from that tree is in this repository.

## Files read

| File | Read for |
| --- | --- |
| `shell/modules/dashboard/dash/Resources.qml` | The idea of a ring per resource with the number inside it, and a card whose height is the panel's rather than its content's. |
| `shell/modules/dashboard/performance/HeroCard.qml` | A hero card that puts one ring in a corner, the label beside it, and a history graph in the space left over. |
| `shell/modules/dashboard/performance/MemoryCard.qml` | A card that centres its content when it has more room than content. |
| `shell/components/Anim.qml` | Durations kept in one place and named by what they are for, rather than typed at each call site. |
| `shell/components/StateLayer.qml` | The hover and press layer as a tint of the text colour over the card's own surface, at low opacity, rather than a second colour. |
| `shell/components/StyledRect.qml` | A card surface whose colour changes with a transition instead of snapping. |

## What the Overview tab took from that reading

- **One ring, not a row of gauges.** The CPU gets a ring with the figure inside it; the other
  numbers are rows with a thin bar under them, because three rings side by side in an 824px card
  reads as a dashboard of dials, and this island is not that.
- **Cards that fill the panel.** A card is given a height and its content is placed inside it, so
  the tab fills the panel at any font size. caelestia's dashboard does the same.
- **Motion in one place.** `qml/Motion.qml` holds the durations and curves, and the ring's sweep and
  the state layer both read from it. caelestia's `Anim.qml` is the same idea with a much larger
  token set (expressive spatial/effects curves, Material 3 durations); ours is four durations and
  four curves, which is what this interface needs.
- **The state layer as a tint.** `qml/Card.qml` draws the hover and press layer as the text colour
  at 0.05 and 0.10 over the card's own surface, so it works on the island's dark base and on a
  glass one without a second palette.

## What it did not take

- caelestia's Material 3 colour tokens, `M3Shapes` dependency, ripple state layer, icon font, or its
  component tree. This island has its own palette roles, its own icons and its own card.
- Its layout: caelestia spreads performance over five cards (hero, memory, network, storage,
  process) in a grid. The Overview tab is three cards — this machine, the next prayer with the Hijri
  date, and the weather or what is playing — because that is what this panel has room for beside the
  tabs it already had.
- Its language. caelestia is a Wayland desktop shell for KDE with its own service layer; this is a
  single island window that reads its numbers from `SystemStats`, the sampler it already had.

If a specific visual turns out to be unreachable without their code, it will be said plainly and
done differently, rather than copied.
