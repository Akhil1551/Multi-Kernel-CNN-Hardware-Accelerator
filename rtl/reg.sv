`timescale 1ns / 1ps

module img_buffer #(
    parameter int IMG_H      = 5,
    parameter int IMG_W      = 5,
    parameter int DATA_WIDTH = 16,
    parameter int ADDR_WIDTH = 8,
    parameter int NUM_GENS   = 9
)(
    input  logic                                clk,
    input  logic                                rst_n,

    input  logic                                wr_en,
    input  logic [ADDR_WIDTH-1:0]               wr_row,
    input  logic [ADDR_WIDTH-1:0]               wr_col,
    input  logic [DATA_WIDTH-1:0]               wr_data,

    input  logic [NUM_GENS-1:0][ADDR_WIDTH-1:0] row_addr,
    input  logic [NUM_GENS-1:0][ADDR_WIDTH-1:0] col_addr,
    input  logic [NUM_GENS-1:0]                 valid,

    output logic [NUM_GENS-1:0][DATA_WIDTH-1:0] pixel_out
);

    logic [DATA_WIDTH-1:0] mem [0:IMG_H-1][0:IMG_W-1];

    initial begin
        for (int r = 0; r < IMG_H; r++) begin
            for (int c = 0; c < IMG_W; c++) begin
                mem[r][c] = DATA_WIDTH'(r * IMG_W + c + 1);
            end
        end
    end

    always_ff @(posedge clk) begin
        if (wr_en) begin
            if (wr_row < ADDR_WIDTH'(IMG_H) && wr_col < ADDR_WIDTH'(IMG_W)) begin
                mem[wr_row][wr_col] <= wr_data;
            end
        end
    end

    always_comb begin
        for (int i = 0; i < NUM_GENS; i++) begin
            if (valid[i] && (row_addr[i] < ADDR_WIDTH'(IMG_H)) && (col_addr[i] < ADDR_WIDTH'(IMG_W))) begin
                pixel_out[i] = mem[row_addr[i]][col_addr[i]];
            end else begin
                pixel_out[i] = '0;
            end
        end
    end

endmodule
