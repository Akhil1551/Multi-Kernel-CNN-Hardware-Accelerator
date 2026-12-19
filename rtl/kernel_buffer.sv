`timescale 1ns / 1ps

module kernel_buffer #(
    parameter int KERNEL_SZ   = 3,
    parameter int DATA_W      = 16,
    parameter int ADDR_WIDTH  = 8,
    parameter int NUM_KERNELS = 3
)(
    input  logic                                      clk,
    input  logic                                      rst_n,

    input  logic                                      k_wr_en,
    input  logic [ADDR_WIDTH-1:0]                     k_wr_ch,
    input  logic [ADDR_WIDTH-1:0]                     k_wr_row,
    input  logic [ADDR_WIDTH-1:0]                     k_wr_col,
    input  logic signed [DATA_W-1:0]                  k_wr_data,

    input  logic                                      k_load,

    output logic signed [NUM_KERNELS-1:0][DATA_W-1:0] k_out,
    output logic [NUM_KERNELS-1:0]                    k_first,
    output logic [NUM_KERNELS-1:0]                    k_valid,
    output logic                                      k_done
);

    logic signed [DATA_W-1:0] k_mem [0:NUM_KERNELS-1][0:KERNEL_SZ-1][0:KERNEL_SZ-1];

    logic [ADDR_WIDTH-1:0] k_row_addr;
    logic [ADDR_WIDTH-1:0] k_col_addr;
    logic                  unused_load_out;
    logic                  base_k_valid;
    logic                  base_k_first;
    logic signed [DATA_W-1:0] base_k_out [NUM_KERNELS];

    logic signed [DATA_W-1:0] k_out_d   [NUM_KERNELS][NUM_KERNELS];
    logic                     k_first_d [NUM_KERNELS][NUM_KERNELS];
    logic                     k_valid_d [NUM_KERNELS][NUM_KERNELS];

    initial begin
        for (int ch = 0; ch < NUM_KERNELS; ch++) begin
            for (int r = 0; r < KERNEL_SZ; r++) begin
                for (int c = 0; c < KERNEL_SZ; c++) begin
                    k_mem[ch][r][c] = DATA_W'((ch + 1) * (r * KERNEL_SZ + c + 1));
                end
            end
        end
    end

    always_ff @(posedge clk) begin
        if (k_wr_en && (k_wr_ch < ADDR_WIDTH'(NUM_KERNELS)) && (k_wr_row < ADDR_WIDTH'(KERNEL_SZ)) && (k_wr_col < ADDR_WIDTH'(KERNEL_SZ))) begin
            k_mem[k_wr_ch][k_wr_row][k_wr_col] <= k_wr_data;
        end
    end

    mini_addr_gen #(
        .ADDR_WIDTH(ADDR_WIDTH)
    ) u_kernel_addr_gen (
        .clk       (clk),
        .rst_n     (rst_n),
        .load      (k_load),
        .start_row ('0),
        .start_col ('0),
        .load_out  (unused_load_out),
        .row_addr  (k_row_addr),
        .col_addr  (k_col_addr),
        .valid     (base_k_valid),
        .done      (k_done)
    );

    assign base_k_first = k_load;

    always_comb begin
        for (int ch = 0; ch < NUM_KERNELS; ch++) begin
            if (base_k_valid && (k_row_addr < ADDR_WIDTH'(KERNEL_SZ)) && (k_col_addr < ADDR_WIDTH'(KERNEL_SZ))) begin
                base_k_out[ch] = k_mem[ch][k_row_addr][k_col_addr];
            end else begin
                base_k_out[ch] = '0;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int ch = 1; ch < NUM_KERNELS; ch++) begin
                for (int s = 0; s < ch; s++) begin
                    k_out_d[ch][s]   <= '0;
                    k_first_d[ch][s] <= 1'b0;
                    k_valid_d[ch][s] <= 1'b0;
                end
            end
        end else begin
            for (int ch = 1; ch < NUM_KERNELS; ch++) begin
                k_out_d[ch][0]   <= base_k_out[ch];
                k_first_d[ch][0] <= base_k_first;
                k_valid_d[ch][0] <= base_k_valid;
                for (int s = 1; s < ch; s++) begin
                    k_out_d[ch][s]   <= k_out_d[ch][s-1];
                    k_first_d[ch][s] <= k_first_d[ch][s-1];
                    k_valid_d[ch][s] <= k_valid_d[ch][s-1];
                end
            end
        end
    end

    always_comb begin
        k_out[0]   = base_k_out[0];
        k_first[0] = base_k_first;
        k_valid[0] = base_k_valid;
        for (int ch = 1; ch < NUM_KERNELS; ch++) begin
            k_out[ch]   = k_out_d[ch][ch-1];
            k_first[ch] = k_first_d[ch][ch-1];
            k_valid[ch] = k_valid_d[ch][ch-1];
        end
    end

endmodule
