`timescale 1ns / 1ps

module tb_mini_addr_gen;

    localparam int ADDR_WIDTH = 8;

    logic                  clk;
    logic                  rst_n;
    logic                  load;
    logic [ADDR_WIDTH-1:0] start_row;
    logic [ADDR_WIDTH-1:0] start_col;

    logic                  load_out;
    logic [ADDR_WIDTH-1:0] row_addr;
    logic [ADDR_WIDTH-1:0] col_addr;
    logic                  valid;
    logic                  done;

    mini_addr_gen #(
        .ADDR_WIDTH(ADDR_WIDTH)
    ) dut (
        .*
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    int cycle_cnt;
    int tap_cnt;

    always @(posedge clk) begin
        if (rst_n) begin
            if (load)
                tap_cnt = 0;
            else if (valid)
                tap_cnt++;
            else
                tap_cnt = -1;

            if (valid) begin
                $display("  %2d   |  %b   | (%2d, %2d)  ||    %b     |   %b   |  Tap %1d  |  (%2d, %2d)  |  %b",
                         cycle_cnt, load, start_row, start_col,
                         load_out, valid, tap_cnt, row_addr, col_addr, done);
            end else begin
                $display("  %2d   |  %b   | (%2d, %2d)  ||    %b     |   %b   |  IDLE   |  (--, --)  |  %b",
                         cycle_cnt, load, start_row, start_col,
                         load_out, valid, done);
            end
            cycle_cnt++;
        end
    end

    initial begin
        rst_n     = 1'b0;
        load      = 1'b0;
        start_row = '0;
        start_col = '0;
        cycle_cnt = 0;
        tap_cnt   = -1;

        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        $display("\n===============================================================================");
        $display(" Cycle | load | start(R,C)|| load_out | valid |  State  | out(R, C)  | done");
        $display("===============================================================================");

        @(negedge clk);

        load      = 1'b1;
        start_row = 8'd10;
        start_col = 8'd20;

        @(negedge clk);
        load      = 1'b0;
        start_row = 8'd99;
        start_col = 8'd99;

        repeat (7) @(negedge clk);

        @(negedge clk);
        $display("-------------------------------------------------------------------------------");
        load      = 1'b1;
        start_row = 8'd4;
        start_col = 8'd8;

        @(negedge clk);
        load      = 1'b0;
        start_row = '0;
        start_col = '0;

        repeat (10) @(negedge clk);

        $display("===============================================================================\n");
        $finish;
    end

endmodule
