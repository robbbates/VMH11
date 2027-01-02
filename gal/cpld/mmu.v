// The MMU, in one ATF1504AS-10 (PLCC-44): a map of memory pages, and the ROM bank by software.
// An option. Without it, three jumpers join A13-A15 to the RAM, and the toggles alone choose the ROM bank.
//
//   write $FEF5   bits 0 to 4: a ROM bank.          bit 7: 1 = this ROM bank, 0 = the one on the toggles
//   write $FEF6   bits 0 to 2: a page of 8K.        bit 7: 1 = the map is on
//   write $FEF7   bits 0 to 5: which 8K of the RAM that page shows
//
// RESET turns both off. Then memory is as it is without this chip, and the ROM bank is the one on the toggles.
//
// Each toggle reaches its line (A14-A18 of the flash) through a resistor. While bit 7 of $FEF5 is 0 this chip lets
// go of the five lines. While it is 1, it is stronger than the resistors.
//
// A ROM bank is left by a write that is the last instruction in it, at the very end, $3FFE. PC has 14 bits and goes from $3FFF on to $0000.
// So the next instruction is the first one in the other ROM bank, as after a RESET, and that ROM bank needs to know nothing of it.

module mmu (
    input             wr_n,       // /WR. A write counts as it ends
    input             reset,      // RESET, high
    input             io,         // high at $FEF0 to $FEFF
    input      [3:0]  a,          // A0 to A3
    input      [15:10] ah,        // A10 to A15, from MARH
    input      [5:0]  d,          // D0 to D5
    input             d7,
    output     [18:13] ra,        // to the RAM. 17 goes out upside down, see below
    output     [18:14] ba         // to the flash
);
    reg [5:0] place [0:7];        // for each page: which 8K of the RAM
    reg [2:0] page;
    reg       on;
    reg [4:0] bank;
    reg       bon;

    always @(posedge wr_n or posedge reset)
        if (reset) begin
            on   <= 0;
            bon  <= 0;
            page <= 0;
        end else if (io && a == 4'h6) begin
            on   <= d7;
            page <= d[2:0];
        end else if (io && a == 4'h5)
            bon  <= d7;

    always @(posedge wr_n) begin
        if (io && a == 4'h7) place[page] <= d;
        if (io && a == 4'h5) bank <= d[4:0];
    end

    // The top 1K is the ROM's own (its cells are at $FE00), so it never moves
    wire top = &ah;
    wire [5:0] r = (on && !top) ? place[ah[15:13]] : {3'b000, ah[15:13]};

    // Pin 30 of the RAM's socket is A17 in a 512K chip, and a second enable in a 128K chip, which has to be high. So A17 goes out upside down:
    // with the map off it is high, and either chip works. A 512K chip then only has its pieces in another order, which nobody can notice
    assign ra = {r[5], ~r[4], r[3:0]};
    assign ba = bon ? bank : 5'bz;
endmodule
