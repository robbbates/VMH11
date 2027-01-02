// Reads what mmu.py did to the chip's fuses, and what they answered, and does the same to mmu.v
`timescale 1ns/1ns
module t;
    reg wr_n = 1, reset = 0; reg [15:0] a = 0; reg [7:0] d = 0; wire [18:13] ra; wire [18:14] ba;
    mmu m (wr_n, reset, a[15:4] == 12'hFEF, a[3:0], a[15:10], d[5:0], d[7], ra, ba);
    integer f, kind, good = 0, bad = 0; reg [10:0] want; reg [1023:0] name;
    initial begin
        if (!$value$plusargs("log=%s", name)) $finish;
        f = $fopen(name, "r");
        while ($fscanf(f, "%d %h %h %b", kind, a, d, want) == 4) begin
            #10;
            if (kind == 0) begin reset = 1; #10 reset = 0; #10; end
            if (kind == 1) begin wr_n = 0; #10 wr_n = 1; #10; end
            if (kind == 2) if ({ba, ra} === want) good = good + 1; else bad = bad + 1;
        end
        $display("%0d looks right, %0d wrong", good, bad); $finish(0);
    end
endmodule
