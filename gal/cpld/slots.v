// The one chip of the slots board, an ATF1504AS-10 (PLCC-44): which slot answers, a timer, and the two bus buffers.
// The computer runs without it, and without the board.
//
// WHICH SLOT. Every slot has the same eight addresses, $FEF0 to $FEF7, and only one hears them. Its number is what was last written to $FEFF, which is
// the scratch register of the computer's own UART: so a program can read the number there too. A RESET makes it 0.
//
//     0         what has no slot: the display board at $FEF0, and the timer below at $FEF1
//     1 to 5    the slots of this board, or 6 to 10 on a second board, whose jumper SECOND is fitted
//
// THE TIMER, while the number is 0. It pulls /IRQ low while ticks wait to be heard. Off after a RESET.
//
//     write $FEF1   bits 0 and 1: 0 off, 1 = 60 ticks a second, 2 = 64, 3 = 100. Every write says "heard": no tick waits any more
//     read  $FEF1   bits 0 and 1: what was written.  Bits 4 to 7: how many ticks wait, up to 15. So a program that was busy for a while still knows the time
//
// The ticks are exact: 7,372,800 is 60 x 122,880, 64 x 115,200 and 100 x 73,728. The first 512 of each is pre, and the rest is count: 240, 225 or 144.
// A tick that comes after a program has looked and before it writes is lost: so write at once. A write does not move the ticks. It is on the first board only.
//
// THE BUFFERS stand between the computer's lines and the slots'. One passes the addresses and the control lines on, always. The other has the data, and
// this chip turns it round: towards the computer only for a read from a card, and it is silent when nobody reads or writes here.

module slots (
    input             clkd,       // the machine's clock
    input             wr_n,       // /WR. A write counts as it ends
    input             reset,      // RESET, high
    input             io,         // high at $FEF0 to $FEFF
    input      [3:0]  a,
    input             rd_n,
    input             second,     // high on a second board
    inout      [7:0]  d,          // the computer's side of the data
    output     [5:1]  sel,        // high: this slot. It takes the place of IO there, on pin 14
    output            irq_n,      // pulled low, or let go: others may pull it too
    output            to_cpu,     // the data buffer: 1 towards the computer, 0 towards the cards
    output            buf_n       // the data buffer: 0 = on
);
    reg [3:0] n;                  // the number
    reg [1:0] rate;
    reg [8:0] pre;
    reg [7:0] count;
    reg       tick;
    reg [3:0] waiting;

    wire here  = io && !a[3];                                    // $FEF0 to $FEF7
    wire timer = here && a[2:0] == 1 && n == 0 && !second;       // $FEF1

    always @(posedge wr_n or posedge reset)
        if (reset) n <= 0;
        else if (io && a == 15) n <= d[3:0];

    always @(posedge wr_n or posedge reset)
        if (reset) rate <= 0;
        else if (timer) rate <= d[1:0];

    wire [7:0] first = rate == 2 ? 31 : rate == 3 ? 112 : 16;    // 256 less 225, 144 or 240
    always @(posedge clkd or posedge reset)
        if (reset) begin pre <= 0; count <= 0; tick <= 0; end
        else begin
            pre  <= pre + 1;
            if (&pre) count <= &count ? first : count + 1;
            tick <= &pre && &count && rate != 0;
        end

    wire heard = timer && !wr_n;
    always @(posedge clkd or posedge heard)
        if (heard) waiting <= 0;
        else if (tick && ~&waiting) waiting <= waiting + 1;

    assign irq_n = waiting != 0 && rate != 0 ? 1'b0 : 1'bz;
    assign d     = timer && !rd_n ? {waiting, 2'b00, rate} : 8'bz;

    genvar i;
    generate for (i = 1; i <= 5; i = i + 1) assign sel[i] = here && n == (second ? i + 5 : i); endgenerate

    // Whose reads come through this board? On the first, everybody's but the timer's. On the second, those of its own slots, and number 0, for the display board stands behind it
    wire through = !second || n == 0 || n >= 6;
    assign to_cpu = here && !rd_n && through && !(n == 0 && a[2:0] == 1);
    assign buf_n  = !(here && !rd_n || io && !wr_n);
endmodule
