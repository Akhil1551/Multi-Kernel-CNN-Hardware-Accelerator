`timescale 1ns / 1ps

module im2col_addr_gen #(
    parameter int ADDR_WIDTH = 8,
    parameter int NUM_GENS   = 9
)(
    input  logic                                clk,
    input  logic                                rst_n,
    input  logic                                en,
    input  logic                                first_load,
    input  logic [ADDR_WIDTH-1:0]               start_row,
    input  logic [ADDR_WIDTH-1:0]               start_col,

    output logic [NUM_GENS-1:0][ADDR_WIDTH-1:0] row_addr,
    output logic [NUM_GENS-1:0][ADDR_WIDTH-1:0] col_addr,
    output logic [NUM_GENS-1:0]                 valid,
    output logic [NUM_GENS-1:0]                 done
);

    logic [NUM_GENS-1:0] gen_load;
    logic [NUM_GENS-1:0] gen_load_out;

    assign gen_load[0]            = first_load | (gen_load_out[NUM_GENS-1] & en);
    assign gen_load[NUM_GENS-1:1] = gen_load_out[NUM_GENS-2:0] & {(NUM_GENS-1){en}};

    genvar i;
    generate
        for (i = 0; i < NUM_GENS; i++) begin : g_mini_addr_gen
            mini_addr_gen #(
                .ADDR_WIDTH(ADDR_WIDTH)
            ) u_mini_addr_gen (
                .clk       (clk),
                .rst_n     (rst_n),
                .load      (gen_load[i]),
                .start_row (start_row),
                .start_col (start_col),
                .load_out  (gen_load_out[i]),
                .row_addr  (row_addr[i]),
                .col_addr  (col_addr[i]),
                .valid     (valid[i]),
                .done      (done[i])
            );
        end
    endgenerate

endmodule
