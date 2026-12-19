`timescale 1ns / 1ps

module im2col_ctrl #(
    parameter int IMG_H      = 5,
    parameter int IMG_W      = 5,
    parameter int KERNEL_SZ  = 3,
    parameter int ADDR_WIDTH = 8
)(
    input  logic                  clk,
    input  logic                  rst_n,

    input  logic                  start,
    output logic                  busy,
    output logic                  conv_done,

    input  logic                  k_done,
    input  logic                  acc_valid,

    output logic                  en,
    output logic                  first_load,
    output logic [ADDR_WIDTH-1:0] start_row,
    output logic [ADDR_WIDTH-1:0] start_col,

    output logic                  k_load
);

    localparam int MAX_ROW   = IMG_H - KERNEL_SZ;
    localparam int MAX_COL   = IMG_W - KERNEL_SZ;
    localparam int TOTAL_WIN = (MAX_ROW + 1) * (MAX_COL + 1);
    localparam int CNT_W     = $clog2(TOTAL_WIN + 1);

    typedef enum logic [1:0] {
        IDLE   = 2'b00,
        STREAM = 2'b01,
        DRAIN  = 2'b10
    } state_t;

    state_t           state;
    logic [CNT_W-1:0] out_cnt;
    logic             k_done_d;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            k_done_d <= 1'b0;
        else
            k_done_d <= k_done;
    end

    assign k_load    = first_load | (k_done_d & en);
    assign busy      = (state != IDLE);
    assign conv_done = (state != IDLE) && acc_valid && (out_cnt == CNT_W'(TOTAL_WIN - 1));

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= IDLE;
            en         <= 1'b0;
            first_load <= 1'b0;
            start_row  <= '0;
            start_col  <= '0;
            out_cnt    <= '0;
        end else begin
            case (state)
                IDLE: begin
                    en         <= 1'b0;
                    first_load <= 1'b0;
                    start_row  <= '0;
                    start_col  <= '0;
                    out_cnt    <= '0;

                    if (start) begin
                        state      <= STREAM;
                        en         <= 1'b1;
                        first_load <= 1'b1;
                        start_row  <= '0;
                        start_col  <= '0;
                    end
                end

                STREAM: begin
                    first_load <= 1'b0;

                    if (acc_valid)
                        out_cnt <= out_cnt + 1'b1;

                    if (start_col == ADDR_WIDTH'(MAX_COL)) begin
                        if (start_row == ADDR_WIDTH'(MAX_ROW)) begin
                            en        <= 1'b0;
                            start_row <= '0;
                            start_col <= '0;
                            state     <= DRAIN;
                        end else begin
                            start_col <= '0;
                            start_row <= start_row + 1'b1;
                        end
                    end else begin
                        start_col <= start_col + 1'b1;
                    end
                end

                DRAIN: begin
                    if (acc_valid) begin
                        if (out_cnt == CNT_W'(TOTAL_WIN - 1)) begin
                            out_cnt <= '0;
                            state   <= IDLE;
                        end else begin
                            out_cnt <= out_cnt + 1'b1;
                        end
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
