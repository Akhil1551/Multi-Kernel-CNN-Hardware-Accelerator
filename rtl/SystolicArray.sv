`timescale 1ns / 1ps

module systolic_array #(
    parameter int DATA_W      = 16,
    parameter int ACC_W       = 36,
    parameter int NUM_WIN     = 9,
    parameter int NUM_KERNELS = 3
)(
    input  logic                                      clk,
    input  logic                                      rst_n,

    input  logic signed [NUM_WIN-1:0][DATA_W-1:0]     pix_in,

    input  logic signed [NUM_KERNELS-1:0][DATA_W-1:0] k_in,
    input  logic [NUM_KERNELS-1:0]                    k_first,
    input  logic [NUM_KERNELS-1:0]                    valid_in,

    input  logic [NUM_WIN-1:0]                        done_in,

    output logic signed [NUM_KERNELS-1:0][ACC_W-1:0]  acc_out,
    output logic [NUM_KERNELS-1:0]                    acc_valid
);

    logic signed [DATA_W-1:0] pix_chain [NUM_WIN][NUM_KERNELS+1];
    logic signed [DATA_W-1:0] k_chain   [NUM_WIN+1][NUM_KERNELS];
    logic                     clr_chain [NUM_WIN+1][NUM_KERNELS];
    logic                     en_chain  [NUM_WIN+1][NUM_KERNELS];
    logic signed [ACC_W-1:0]  pe_acc    [NUM_WIN][NUM_KERNELS];

    genvar r, c;
    generate
        for (r = 0; r < NUM_WIN; r++) begin : g_pix_in
            assign pix_chain[r][0] = signed'(pix_in[r]);
        end

        for (c = 0; c < NUM_KERNELS; c++) begin : g_k_in
            assign k_chain[0][c]   = k_in[c];
            assign clr_chain[0][c] = k_first[c];
            assign en_chain[0][c]  = valid_in[c];
        end

        for (r = 0; r < NUM_WIN; r++) begin : g_row
            for (c = 0; c < NUM_KERNELS; c++) begin : g_col
                pe #(
                    .DATA_W (DATA_W),
                    .ACC_W  (ACC_W)
                ) u_pe (
                    .clk     (clk),
                    .rst_n   (rst_n),
                    .pix_in  (pix_chain[r][c]),
                    .pix_out (pix_chain[r][c+1]),
                    .k_in    (k_chain[r][c]),
                    .k_out   (k_chain[r+1][c]),
                    .clr_in  (clr_chain[r][c]),
                    .clr_out (clr_chain[r+1][c]),
                    .en_in   (en_chain[r][c]),
                    .en_out  (en_chain[r+1][c]),
                    .acc_out (pe_acc[r][c])
                );
            end
        end
    endgenerate

    logic [NUM_WIN-1:0] pe_done_d [NUM_KERNELS];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int col = 0; col < NUM_KERNELS; col++) begin
                pe_done_d[col] <= '0;
            end
        end else begin
            pe_done_d[0] <= done_in;
            for (int col = 1; col < NUM_KERNELS; col++) begin
                pe_done_d[col] <= pe_done_d[col-1];
            end
        end
    end

    always_comb begin
        for (int col = 0; col < NUM_KERNELS; col++) begin
            acc_out[col]   = '0;
            acc_valid[col] = |pe_done_d[col];

            for (int row = 0; row < NUM_WIN; row++) begin
                if (pe_done_d[col][row]) begin
                    acc_out[col] = pe_acc[row][col];
                end
            end
        end
    end

endmodule