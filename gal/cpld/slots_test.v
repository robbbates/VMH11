// Reads what slots.py did to the chip's fuses, and what they answered, and does the same to slots.v
`timescale 1ns/1ns
module t;
    reg clkd = 1, wr_n = 1, rd_n = 1, reset = 0, second = 0, mine = 1; reg [15:0] a = 0; reg [7:0] b = 0; wire [7:0] d; wire [5:1] sel; wire irq_n, to_cpu, buf_n;
    assign d = mine ? b : 8'bz;
    slots m (clkd, wr_n, reset, a[15:4] == 12'hFEF, a[3:0], rd_n, second, d, sel, irq_n, to_cpu, buf_n);
    integer f, kind, good = 0, bad = 0; reg [23:0] want; reg [1023:0] name;
`ifdef LENGTH
    integer clocks, last, r;
    always @(posedge clkd) clocks = clocks + 1;
    initial begin
        clocks = 0; #5 reset = 1; #5 reset = 0;
        for (r = 1; r < 4; r = r + 1) begin
            a = 16'hFEF1; b = r; wr_n = 0; #5 wr_n = 1; a = 0; mine = 0;
            repeat (4) begin
                f = m.waiting; while (m.waiting == f) begin #5 clkd = 0; #5 clkd = 1; #1; end
                $display("rate %0d: a tick after %0d clocks, %0d wait", r, clocks - last, m.waiting); last = clocks;
            end
            mine = 1;
        end
        $finish(0);
    end
`else
    initial begin
        if (!$value$plusargs("log=%s", name)) $finish;
        f = $fopen(name, "r");
        while ($fscanf(f, "%d %h %h %d %b", kind, a, b, second, want) == 5) begin
            if (kind == 5) {m.tick, m.rate, m.waiting, m.count, m.pre} = want;                     // into the middle of things
            else if (kind == 0) begin #5 reset = 1; #10 reset = 0; #5; end
            else begin
                rd_n = kind != 2; mine = kind != 2;
                #5 clkd = 0; wr_n = kind != 1; #10;
                // (on a write the lines carry what the test puts there)
                if ({buf_n, to_cpu, irq_n, sel} === want[15:8] && (kind != 2 || d === want[7:0])) good = good + 1;
                else begin bad = bad + 1; if (bad < 10) $display("step %0d at %h: %b, not %b", kind, a, {buf_n, to_cpu, irq_n, sel, d}, want); end
                clkd = 1; #1 wr_n = 1; #4 rd_n = 1;
            end
        end
        $display("%0d looks right, %0d wrong", good, bad); $finish(0);
    end
`endif
endmodule
