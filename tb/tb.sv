`timescale 1ns / 1ps

module tb_top_cnn;

    localparam int IMG_H       = 5;
    localparam int IMG_W       = 5;
    localparam int KERNEL_SZ   = 3;
    localparam int OUT_H       = IMG_H - KERNEL_SZ + 1;
    localparam int OUT_W       = IMG_W - KERNEL_SZ + 1;
    localparam int DATA_W      = 16;
    localparam int ACC_W       = 36;
    localparam int ADDR_WIDTH  = 8;
    localparam int NUM_KERNELS = 3;

    logic                                     clk;
    logic                                     rst_n;
    logic                                     start;
    logic                                     busy;
    logic                                     conv_done;
    logic signed [NUM_KERNELS-1:0][ACC_W-1:0] acc_out_mon;
    logic [NUM_KERNELS-1:0]                   acc_valid_mon;
    logic                                     ofm_done;
    logic signed [ACC_W-1:0]                  ofm_rd_data;

    cnn_top #(
        .IMG_H      (IMG_H),
        .IMG_W      (IMG_W),
        .KERNEL_SZ  (KERNEL_SZ),
        .DATA_W     (DATA_W),
        .ACC_W      (ACC_W),
        .ADDR_WIDTH (ADDR_WIDTH),
        .NUM_GENS   (9),
        .NUM_KERNELS(NUM_KERNELS)
    ) u_cnn_top (
        .clk           (clk),
        .rst_n         (rst_n),
        .start         (start),
        .busy          (busy),
        .conv_done     (conv_done),
        .img_wr_en     (1'b0),
        .img_wr_row    ('0),
        .img_wr_col    ('0),
        .img_wr_data   ('0),
        .k_wr_en       (1'b0),
        .k_wr_ch       ('0),
        .k_wr_row      ('0),
        .k_wr_col      ('0),
        .k_wr_data     ('0),
        .acc_out_mon   (acc_out_mon),
        .acc_valid_mon (acc_valid_mon),
        .ofm_done      (ofm_done),
        .ofm_rd_ch     ('0),
        .ofm_rd_row    ('0),
        .ofm_rd_col    ('0),
        .ofm_rd_data   (ofm_rd_data)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    int cycle_cnt;
    int errors;

    always @(posedge clk) begin
        if (rst_n) begin
            for (int ch = 0; ch < NUM_KERNELS; ch++) begin
                if (acc_valid_mon[ch]) begin
                    $display("  Cyc %2d: >>> K%0d OFM Written: acc_out = %0d <<<", cycle_cnt, ch, $signed(acc_out_mon[ch]));
                end
            end
            cycle_cnt++;
        end
    end

    initial begin
        rst_n     = 1'b0;
        start     = 1'b0;
        cycle_cnt = 0;
        errors    = 0;

        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;

        wait (ofm_done == 1'b1);
        @(negedge clk);
        @(negedge clk);

        $display("\n============================================================================================================================");
        $display(" TOP-LEVEL ACCELERATOR CONVOLUTION COMPLETE!");
        for (int ch = 0; ch < NUM_KERNELS; ch++) begin
            $display(" KERNEL %0d STORED %0dx%0d OUTPUT FEATURE MAP:", ch, OUT_H, OUT_W);
            for (int r = 0; r < OUT_H; r++) begin
                $write("   Row %0d: [", r);
                for (int c = 0; c < OUT_W; c++) begin
                    int exp_val;
                    exp_val = 0;
                    for (int kr = 0; kr < KERNEL_SZ; kr++)
                        for (int kc = 0; kc < KERNEL_SZ; kc++)
                            exp_val += ((r + kr) * IMG_W + (c + kc) + 1) * ((ch + 1) * (kr * KERNEL_SZ + kc + 1));
                    if (u_cnn_top.u_output_buffer.out_mem[ch][r][c] !== ACC_W'(exp_val)) begin
                        errors++;
                    end
                    $write(" %6d ", u_cnn_top.u_output_buffer.out_mem[ch][r][c]);
                end
                $display("]");
            end
        end
        if (errors == 0)
            $display(" PASS: All %0d outputs match expected values.", NUM_KERNELS * OUT_H * OUT_W);
        else
            $display(" FAIL: %0d mismatches found.", errors);
        $display("============================================================================================================================\n");
        $finish;
    end

endmodule
