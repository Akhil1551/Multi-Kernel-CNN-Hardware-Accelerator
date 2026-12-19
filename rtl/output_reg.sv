`timescale 1ns / 1ps

module output_buffer #(
    parameter int IMG_H       = 5,
    parameter int IMG_W       = 5,
    parameter int KERNEL_SZ   = 3,
    parameter int ACC_W       = 36,
    parameter int ADDR_WIDTH  = 8,
    parameter int NUM_KERNELS = 3,
    parameter bit EN_RELU     = 1'b1
)(
    input  logic                                     clk,
    input  logic                                     rst_n,

    input  logic [NUM_KERNELS-1:0]                   acc_valid,
    input  logic signed [NUM_KERNELS-1:0][ACC_W-1:0] acc_in,

    input  logic [ADDR_WIDTH-1:0]                    ofm_rd_ch,
    input  logic [ADDR_WIDTH-1:0]                    ofm_rd_row,
    input  logic [ADDR_WIDTH-1:0]                    ofm_rd_col,
    output logic signed [ACC_W-1:0]                  ofm_rd_data,

    output logic [NUM_KERNELS-1:0][ADDR_WIDTH-1:0]   wr_row_mon,
    output logic [NUM_KERNELS-1:0][ADDR_WIDTH-1:0]   wr_col_mon,
    output logic                                     ofm_done
);

    localparam int OUT_H = IMG_H - KERNEL_SZ + 1;
    localparam int OUT_W = IMG_W - KERNEL_SZ + 1;

    logic signed [ACC_W-1:0] out_mem [0:NUM_KERNELS-1][0:OUT_H-1][0:OUT_W-1];

    logic [ADDR_WIDTH-1:0] wr_row [NUM_KERNELS];
    logic [ADDR_WIDTH-1:0] wr_col [NUM_KERNELS];

    always_comb begin
        for (int ch = 0; ch < NUM_KERNELS; ch++) begin
            wr_row_mon[ch] = wr_row[ch];
            wr_col_mon[ch] = wr_col[ch];
        end
    end

    assign ofm_done = acc_valid[NUM_KERNELS-1] &&
                      (wr_row[NUM_KERNELS-1] == ADDR_WIDTH'(OUT_H - 1)) &&
                      (wr_col[NUM_KERNELS-1] == ADDR_WIDTH'(OUT_W - 1));

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int ch = 0; ch < NUM_KERNELS; ch++) begin
                wr_row[ch] <= '0;
                wr_col[ch] <= '0;
                for (int r = 0; r < OUT_H; r++) begin
                    for (int c = 0; c < OUT_W; c++) begin
                        out_mem[ch][r][c] <= '0;
                    end
                end
            end
        end else begin
            for (int ch = 0; ch < NUM_KERNELS; ch++) begin
                if (acc_valid[ch]) begin
                    out_mem[ch][wr_row[ch]][wr_col[ch]] <= (EN_RELU && acc_in[ch][ACC_W-1]) ? '0 : signed'(acc_in[ch]);

                    if (wr_col[ch] == ADDR_WIDTH'(OUT_W - 1)) begin
                        wr_col[ch] <= '0;
                        if (wr_row[ch] == ADDR_WIDTH'(OUT_H - 1)) begin
                            wr_row[ch] <= '0;
                        end else begin
                            wr_row[ch] <= wr_row[ch] + 1'b1;
                        end
                    end else begin
                        wr_col[ch] <= wr_col[ch] + 1'b1;
                    end
                end
            end
        end
    end

    always_comb begin
        if ((ofm_rd_ch < ADDR_WIDTH'(NUM_KERNELS)) && (ofm_rd_row < ADDR_WIDTH'(OUT_H)) && (ofm_rd_col < ADDR_WIDTH'(OUT_W)))
            ofm_rd_data = out_mem[ofm_rd_ch][ofm_rd_row][ofm_rd_col];
        else
            ofm_rd_data = '0;
    end

endmodule
