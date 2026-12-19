
`timescale 1ns / 1ps

module tb_im2col_with_buffer;

    localparam int IMG_H      = 5;
    localparam int IMG_W      = 5;
    localparam int KERNEL_SZ  = 3;
    localparam int DATA_WIDTH = 16;
    localparam int ADDR_WIDTH = 8;
    localparam int NUM_GENS   = 9;

    logic                                clk;
    logic                                rst_n;
    logic                                en;
    logic                                first_load;
    logic [ADDR_WIDTH-1:0]               start_row;
    logic [ADDR_WIDTH-1:0]               start_col;

    logic                                wr_en;
    logic [ADDR_WIDTH-1:0]               wr_row;
    logic [ADDR_WIDTH-1:0]               wr_col;
    logic [DATA_WIDTH-1:0]               wr_data;

    logic [NUM_GENS-1:0][ADDR_WIDTH-1:0] row_addr;
    logic [NUM_GENS-1:0][ADDR_WIDTH-1:0] col_addr;
    logic [NUM_GENS-1:0]                 valid;
    logic [NUM_GENS-1:0]                 done;
    logic [NUM_GENS-1:0][DATA_WIDTH-1:0] pixel_out;

    im2col_addr_gen #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .NUM_GENS  (NUM_GENS)
    ) u_addr_gen (
        .clk       (clk),
        .rst_n     (rst_n),
        .en        (en),
        .first_load(first_load),
        .start_row (start_row),
        .start_col (start_col),
        .row_addr  (row_addr),
        .col_addr  (col_addr),
        .valid     (valid),
        .done      (done)
    );

    img_buffer #(
        .IMG_H     (IMG_H),
        .IMG_W     (IMG_W),
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .NUM_GENS  (NUM_GENS)
    ) u_img_buffer (
        .clk      (clk),
        .rst_n    (rst_n),
        .wr_en    (wr_en),
        .wr_row   (wr_row),
        .wr_col   (wr_col),
        .wr_data  (wr_data),
        .row_addr (row_addr),
        .col_addr (col_addr),
        .valid    (valid),
        .pixel_out(pixel_out)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    int cycle_cnt;

    function automatic string fmt_pix(
        input logic                  v,
        input logic                  d,
        input logic [DATA_WIDTH-1:0] p
    );
        if (!v)      return "   --   ";
        else if (d)  return $sformatf("  %3d*  ", p);
        else         return $sformatf("  %3d   ", p);
    endfunction

    always @(posedge clk) begin
        if (rst_n) begin
            string bus_str;
            if (en) bus_str = $sformatf("(%1d,%1d)", start_row, start_col);
            else    bus_str = " --  ";

            $display("  %2d  |  %b |   %s  ||%s|%s|%s|%s|%s|%s|%s|%s|%s|",
                cycle_cnt, en, bus_str,
                fmt_pix(valid[0], done[0], pixel_out[0]),
                fmt_pix(valid[1], done[1], pixel_out[1]),
                fmt_pix(valid[2], done[2], pixel_out[2]),
                fmt_pix(valid[3], done[3], pixel_out[3]),
                fmt_pix(valid[4], done[4], pixel_out[4]),
                fmt_pix(valid[5], done[5], pixel_out[5]),
                fmt_pix(valid[6], done[6], pixel_out[6]),
                fmt_pix(valid[7], done[7], pixel_out[7]),
                fmt_pix(valid[8], done[8], pixel_out[8])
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
        wr_en      = 1'b0;
        wr_row     = '0;
        wr_col     = '0;
        wr_data    = '0;
        cycle_cnt  = 0;

        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        $display("\n--- Pre-loaded %0dx%0d Image Buffer Matrix ---", IMG_H, IMG_W);
        for (int r = 0; r < IMG_H; r++) begin
            $write("Row %0d: [", r);
            for (int c = 0; c < IMG_W; c++) begin
                $write(" %3d ", u_img_buffer.mem[r][c]);
            end
            $display("]");
        end

        $display("\n=================================================================================================================");
        $display("  Cyc | en | Bus(R,C) ||  Pix 0 |  Pix 1 |  Pix 2 |  Pix 3 |  Pix 4 |  Pix 5 |  Pix 6 |  Pix 7 |  Pix 8 |");
        $display("=================================================================================================================");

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

        $display("=================================================================================================================");
        $display(" Note: '*' denotes done=1 (final 9th pixel of that generator's 3x3 window).\n");
        $finish;
    end

endmodule