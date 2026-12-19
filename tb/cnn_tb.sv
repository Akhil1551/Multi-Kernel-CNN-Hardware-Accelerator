`timescale 1ns / 1ps

`define PE_ROW(I) \
    $strobe("| %0d | %2d %2d | %b | %4d %4d %5d %6d | %4d %4d %5d %6d | %4d %4d %5d %6d |", I, \
            dut.row_addr[I], dut.col_addr[I], dut.valid[I], \
            dut.u_systolic_array.g_row[I].g_col[0].u_pe.pix_in, \
            dut.u_systolic_array.g_row[I].g_col[0].u_pe.k_in, \
            dut.u_systolic_array.g_row[I].g_col[0].u_pe.prod, \
            dut.u_systolic_array.g_row[I].g_col[0].u_pe.acc_out, \
            dut.u_systolic_array.g_row[I].g_col[1].u_pe.pix_in, \
            dut.u_systolic_array.g_row[I].g_col[1].u_pe.k_in, \
            dut.u_systolic_array.g_row[I].g_col[1].u_pe.prod, \
            dut.u_systolic_array.g_row[I].g_col[1].u_pe.acc_out, \
            dut.u_systolic_array.g_row[I].g_col[2].u_pe.pix_in, \
            dut.u_systolic_array.g_row[I].g_col[2].u_pe.k_in, \
            dut.u_systolic_array.g_row[I].g_col[2].u_pe.prod, \
            dut.u_systolic_array.g_row[I].g_col[2].u_pe.acc_out);

module tb_cnn_test_top;

    localparam int IMG_H       = 5;
    localparam int IMG_W       = 5;
    localparam int K           = 3;
    localparam int OUT_N       = 3;
    localparam int NUM_KERNELS = 3;
    localparam int NUM_SETS    = 1;

    logic                                clk = 0;
    logic                                rst_n, start;
    logic                                busy, conv_done, ofm_done;
    logic                                img_wr_en, k_wr_en;
    logic [7:0]                          img_wr_row, img_wr_col, k_wr_ch, k_wr_row, k_wr_col;
    logic [15:0]                         img_wr_data;
    logic signed [15:0]                  k_wr_data;
    logic signed [NUM_KERNELS-1:0][35:0] acc_out_mon;
    logic [NUM_KERNELS-1:0]              acc_valid_mon;
    logic [7:0]                          ofm_rd_ch, ofm_rd_row, ofm_rd_col;
    logic signed [35:0]                  ofm_rd_data;

    cnn_top #(
        .IMG_H      (IMG_H),
        .IMG_W      (IMG_W),
        .KERNEL_SZ  (K),
        .NUM_KERNELS(NUM_KERNELS)
    ) dut (
        .clk          (clk),
        .rst_n        (rst_n),
        .start        (start),
        .busy         (busy),
        .conv_done    (conv_done),
        .img_wr_en    (img_wr_en),
        .img_wr_row   (img_wr_row),
        .img_wr_col   (img_wr_col),
        .img_wr_data  (img_wr_data),
        .k_wr_en      (k_wr_en),
        .k_wr_ch      (k_wr_ch),
        .k_wr_row     (k_wr_row),
        .k_wr_col     (k_wr_col),
        .k_wr_data    (k_wr_data),
        .acc_out_mon  (acc_out_mon),
        .acc_valid_mon(acc_valid_mon),
        .ofm_done     (ofm_done),
        .ofm_rd_ch    (ofm_rd_ch),
        .ofm_rd_row   (ofm_rd_row),
        .ofm_rd_col   (ofm_rd_col),
        .ofm_rd_data  (ofm_rd_data)
    );

    always #5 clk = ~clk;

    int img      [NUM_SETS][IMG_H][IMG_W];
    int ker      [NUM_SETS][NUM_KERNELS][K][K];
    int result   [NUM_KERNELS][OUT_N][OUT_N];
    int expected [NUM_KERNELS][OUT_N][OUT_N];
    int total_errors = 0;

    initial begin
        for (int s = 0; s < NUM_SETS; s++) begin
            for (int r = 0; r < IMG_H; r++)
                for (int c = 0; c < IMG_W; c++)
                    img[s][r][c] = r * IMG_W + c + 1;
            for (int ch = 0; ch < NUM_KERNELS; ch++)
                for (int r = 0; r < K; r++)
                    for (int c = 0; c < K; c++)
                        ker[s][ch][r][c] = (ch + 1) * (r * K + c + 1);
        end
    end

    logic log_en = 0;
    int   cyc    = 0;

    always @(posedge clk) if (log_en) begin
        cyc = cyc + 1;
        $strobe("");
        $strobe("=== Cycle %0d  (t = %0t) ===", cyc, $time);
        $strobe("CTRL  : state=%0d en=%b first_load=%b k_load=%b start_row=%0d start_col=%0d busy=%b conv_done=%b",
                dut.u_ctrl.state, dut.en, dut.first_load, dut.k_load,
                dut.start_row, dut.start_col, busy, conv_done);
        $strobe("KBUF  : k_valid=%b k_first=%b k_done=%b k_addr=(%0d,%0d) k_out=(%0d, %0d, %0d)",
                dut.k_valid, dut.k_first, dut.k_done,
                dut.u_kernel_buffer.k_row_addr, dut.u_kernel_buffer.k_col_addr,
                $signed(dut.k_out[0]), $signed(dut.k_out[1]), $signed(dut.k_out[2]));
        $strobe("+---+-------+---+------------------------+------------------------+------------------------+");
        $strobe("|   |       |   |    Col 0 (Kernel 0)    |    Col 1 (Kernel 1)    |    Col 2 (Kernel 2)    |");
        $strobe("|PE | rw cl | v |  pix  kin  prod    acc |  pix  kin  prod    acc |  pix  kin  prod    acc |");
        $strobe("+---+-------+---+------------------------+------------------------+------------------------+");
        `PE_ROW(0) `PE_ROW(1) `PE_ROW(2)
        `PE_ROW(3) `PE_ROW(4) `PE_ROW(5)
        `PE_ROW(6) `PE_ROW(7) `PE_ROW(8)
        $strobe("+---+-------+---+------------------------+------------------------+------------------------+");
        $strobe("SYSARR: pe_done_d=(%b, %b, %b) acc_valid=%b acc_out=(%0d, %0d, %0d)",
                dut.u_systolic_array.pe_done_d[0],
                dut.u_systolic_array.pe_done_d[1],
                dut.u_systolic_array.pe_done_d[2],
                acc_valid_mon, $signed(acc_out_mon[0]), $signed(acc_out_mon[1]), $signed(acc_out_mon[2]));
        $strobe("OBUF  : ch0=(%0d,%0d) ch1=(%0d,%0d) ch2=(%0d,%0d) ofm_done=%b",
                dut.wr_row_mon[0], dut.wr_col_mon[0],
                dut.wr_row_mon[1], dut.wr_col_mon[1],
                dut.wr_row_mon[2], dut.wr_col_mon[2],
                ofm_done);
    end

    task run_set(input int s);
        int timeout;
        int set_errors;
        int sum;
        begin
            set_errors = 0;
            $display("\n#################### DATA SET %0d ####################", s);
            $display("Image:");
            for (int r = 0; r < IMG_H; r++)
                $display("  %4d %4d %4d %4d %4d", img[s][r][0], img[s][r][1], img[s][r][2],
                         img[s][r][3], img[s][r][4]);
            for (int ch = 0; ch < NUM_KERNELS; ch++) begin
                $display("Kernel %0d:", ch);
                for (int r = 0; r < K; r++)
                    $display("  %4d %4d %4d", ker[s][ch][r][0], ker[s][ch][r][1], ker[s][ch][r][2]);
            end

            rst_n = 0; start = 0; img_wr_en = 0; k_wr_en = 0;
            img_wr_row = 0; img_wr_col = 0; img_wr_data = 0;
            k_wr_ch = 0; k_wr_row = 0; k_wr_col = 0; k_wr_data = 0;
            ofm_rd_ch = 0; ofm_rd_row = 0; ofm_rd_col = 0;
            repeat (3) @(negedge clk);
            rst_n = 1;
            @(negedge clk);

            for (int r = 0; r < IMG_H; r++)
                for (int c = 0; c < IMG_W; c++) begin
                    img_wr_en = 1; img_wr_row = r; img_wr_col = c;
                    img_wr_data = img[s][r][c];
                    @(negedge clk);
                end
            img_wr_en = 0;

            for (int ch = 0; ch < NUM_KERNELS; ch++)
                for (int r = 0; r < K; r++)
                    for (int c = 0; c < K; c++) begin
                        k_wr_en = 1; k_wr_ch = ch; k_wr_row = r; k_wr_col = c;
                        k_wr_data = ker[s][ch][r][c];
                        @(negedge clk);
                    end
            k_wr_en = 0;

            cyc = 0;
            log_en = 1;
            start = 1;
            @(negedge clk);
            start = 0;

            timeout = 0;
            while (!conv_done && timeout < 200) begin
                @(negedge clk);
                timeout++;
            end
            repeat (3) @(negedge clk);
            log_en = 0;

            for (int ch = 0; ch < NUM_KERNELS; ch++) begin
                for (int r = 0; r < OUT_N; r++) begin
                    for (int c = 0; c < OUT_N; c++) begin
                        sum = 0;
                        for (int kr = 0; kr < K; kr++)
                            for (int kc = 0; kc < K; kc++)
                                sum += img[s][r + kr][c + kc] * ker[s][ch][kr][kc];
                        if (sum < 0) sum = 0;
                        expected[ch][r][c] = sum;

                        ofm_rd_ch = ch; ofm_rd_row = r; ofm_rd_col = c;
                        #1;
                        result[ch][r][c] = ofm_rd_data;
                        if (result[ch][r][c] !== expected[ch][r][c]) begin
                            $display("ERROR set=%0d ch=%0d (%0d,%0d): got %0d, expected %0d",
                                     s, ch, r, c, result[ch][r][c], expected[ch][r][c]);
                            set_errors++;
                        end
                    end
                end

                $display("\n---- FINAL OUTPUT (data set %0d, kernel %0d, after ReLU) ----", s, ch);
                for (int r = 0; r < OUT_N; r++)
                    $display("  %10d %10d %10d", result[ch][r][0], result[ch][r][1], result[ch][r][2]);
            end

            if (timeout >= 200) begin
                $display("WARNING: timed out waiting for conv_done");
                set_errors++;
            end
            if (set_errors == 0)
                $display("DATA SET %0d PASS", s);
            else
                $display("DATA SET %0d FAIL (%0d errors)", s, set_errors);
            total_errors += set_errors;
        end
    endtask

    initial begin
        for (int s = 0; s < NUM_SETS; s++)
            run_set(s);
        if (total_errors == 0)
            $display("\nAll data sets PASSED.");
        else
            $display("\nFAILED with %0d total errors.", total_errors);
        $finish;
    end

endmodule
