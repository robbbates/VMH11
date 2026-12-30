# Little expansion cards: an idea

Robb's, 29 December 2026: "a bunch of little expansion boards". **Nothing here is decided, and he may think of more cards.** The computer stays at 11 chips, and runs without any of it.

## How a card is chosen

J4 has eight free addresses, `$FEF0` to `$FEF7`. **A slot number says whose they are.** A program writes it to `$FEFF`, the UART's scratch register, which keeps a byte and does nothing with it, so it can be read there too. [The panel](../docs/panel.md)'s GAL listens in on that write. Slot 0 is the panel, and a reset chooses it, so a ROM that knows nothing of cards works as it does today. Slots 1 to 3 are cards.

- **No chip more:** it fits the panel's one 22V10, which is full then. The catch: no card without the panel.
- **The panel makes the cards' strobes too,** `CWR` and `CRD`. So a card decodes nothing, and has 20 wires: +5V, two grounds, D0 to D7, A0 to A2, its select, the two strobes, CLKD, RESET and `/IRQ`.
- **Not by a wider IO window.** The jumper WIDE IO moves the main UART to `$FEE8`, and nearly every ROM would have to change.

## The cards so far

| Card | Chips | |
|---|---|---|
| **Serial** | A TL16C550C | CS0 and CS1 to its select, /CS2 to ground, its clock from CLKD |
| **Timer** | A 74HC4040 and a 22V10 | 60 ticks a second, and it can pull `/IRQ`, which nothing in the machine looks at yet: [`interrupts.md`](interrupts.md) |
| **Sound** | An SN76489 and a 22V10 | The sound chip needs its byte for some 9 microseconds, and a write is over in half a step. So the GAL keeps it, and halves the clock to 3.69 MHz |

Tried, from their fuses: the panel's GAL with the slots in it, the timer's and the sound card's: `python3 experiments/box/check.py`. Today's `panel.asm` passes its test with that panel GAL. The sources are in [`experiments/box/`](../experiments/box/).

## How it could all go into the 17S

Reckoned from Serpac's drawing, and Robb's Picoterm board measured in a photo, by its pins: 99 x 47 mm.

| | |
|---|---|
| **The terminal** | On the right, its 99 mm from back to front, parts up, the VGA end at the back: so its cut corner clears the box's post, by 0.3 mm. 6 mm above the main board, with only low parts under it |
| Off the terminal | The VGA socket, the USB-A socket, the pin header, the buzzer, and the two jumpers with their pins. It needs four wires: +5V, ground and serial both ways |
| **The cards** | Three at the back left, on edge, from back to front, 15 mm apart, with no chips under them. Each could be 66 mm long, 31 mm high at the back and 17 in front, less a notch for its connector |
| **The 11 chips** | RAM, UART, flash and the clock behind, in the middle. The eight GALs in one row in front of them |
| **The back wall** | 23 mm of height below the panel board. All plugs in the right opening, in two rows: the SD card and USB serial modules below, because they are deep, and the VGA socket and the keyboard's USB above them, because they are shallow and the lid slopes. The power jack beside them. About 63 of the 68 mm, with typical widths |
| The left opening | For the cards' own plugs |
| The holes | One rectangle for each opening, and a printed plate in it |

**Not known:** whether the tracks fit (four layers would help), the modules' real sizes, and how a bus behaves that goes up to the panel and down again on a ribbon.
