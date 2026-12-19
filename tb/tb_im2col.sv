`timescale 1ns / 1ps

module tb_im2col_addr_gen;

    localparam int ADDR_WIDTH = 8;
    localparam int NUM_GENS   = 9;
    localparam int IMG_H      = 5;
    localparam int IMG_W      = 5;
    localparam int KERNEL_SZ  = 3;

    logic                                clk;
    logic                                rst_n;
    logic                                en;
    logic                                first_load;
    logic [ADDR_WIDTH-1:0]               start_row;
    logic [ADDR_WIDTH-1:0]               start_col;

    logic [NUM_GENS-1:0][ADDR_WIDTH-1:0] row_addr;
    logic [NUM_GENS-1:0][ADDR_WIDTH-1:0] col_addr;
    logic [NUM_GENS-1:0]                 valid;
    logic [NUM_GENS-1:0]                 done;

    im2col_addr_gen #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .NUM_GENS  (NUM_GENS)
    ) dut (
        .*
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    int cycle_cnt;

    function automatic string fmt_gen(
        input logic                  v,
        input logic                  d,
        input logic [ADDR_WIDTH-1:0] r,
        input logic [ADDR_WIDTH-1:0] c
    );
        if (!v)      return " (--,--) ";
        else if (d)  return $sformatf(" (%1d,%1d)* ", r, c);
        else         return $sformatf("  (%1d,%1d)  ", r, c);
    endfunction

    always @(posedge clk) begin
        if (rst_n) begin
            string bus_str;
            if (en) bus_str = $sformatf("(%1d,%1d)", start_row, start_col);
            else    bus_str = " --  ";

            $display("  %2d  |  %b |   %s  ||%s|%s|%s|%s|%s|%s|%s|%s|%s|",
                cycle_cnt, en, bus_str,
                fmt_gen(valid[0], done[0], row_addr[0], col_addr[0]),
                fmt_gen(valid[1], done[1], row_addr[1], col_addr[1]),
                fmt_gen(valid[2], done[2], row_addr[2], col_addr[2]),
                fmt_gen(valid[3], done[3], row_addr[3], col_addr[3]),
                fmt_gen(valid[4], done[4], row_addr[4], col_addr[4]),
                fmt_gen(valid[5], done[5], row_addr[5], col_addr[5]),
                fmt_gen(valid[6], done[6], row_addr[6], col_addr[6]),
                fmt_gen(valid[7], done[7], row_addr[7], col_addr[7]),
                fmt_gen(valid[8], done[8], row_addr[8], col_addr[8])
            );
            cycle_cnt++;
        end
    end

    initial begin
        rst_n      = 1'b0;
        en         = 1'b0;
        first_load = 1'b0;
        start_row  = '0;
        start_col  = '0;
        cycle_cnt  = 0;

        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        $display("\n==========================================================================================================================");
        $display("  Cyc | en | Bus(R,C) ||  Gen 0  |  Gen 1  |  Gen 2  |  Gen 3  |  Gen 4  |  Gen 5  |  Gen 6  |  Gen 7  |  Gen 8  |");
        $display("==========================================================================================================================");

        @(negedge clk);

        for (int r = 0; r <= IMG_H - KERNEL_SZ; r++) begin
            for (int c = 0; c <= IMG_W - KERNEL_SZ; c++) begin
                en         = 1'b1;
                first_load = (r == 0 && c == 0) ? 1'b1 : 1'b0;
                start_row  = ADDR_WIDTH'(r);
                start_col  = ADDR_WIDTH'(c);
                @(negedge clk);
            end
        end

        en         = 1'b0;
        first_load = 1'b0;
        start_row  = '0;
        start_col  = '0;

        repeat (9) @(negedge clk);

        $display("==========================================================================================================================");
        $display(" Note: '*' denotes done=1 (9th tap of that generator's 3x3 window).\n");
        $finish;
    end

endmodule
