`timescale 1ns/1ps

module tb_sys_g;

  localparam int DATA_W      = 16;
  localparam int ACC_W       = 36;
  localparam int NUM_WIN     = 9;
  localparam int NUM_KERNELS = 3;
  localparam int TAPS        = 9;
  localparam int NUM_BATCHES = 2;

  logic                                      clk = 1'b0;
  logic                                      rst_n;
  logic signed [NUM_WIN-1:0][DATA_W-1:0]     pix_in;
  logic signed [NUM_KERNELS-1:0][DATA_W-1:0] k_in;
  logic [NUM_KERNELS-1:0]                    k_first;
  logic [NUM_KERNELS-1:0]                    valid_in;
  logic [NUM_WIN-1:0]                        done_in;
  logic signed [NUM_KERNELS-1:0][ACC_W-1:0]  acc_out;
  logic [NUM_KERNELS-1:0]                    acc_valid;

  logic signed [DATA_W-1:0] win [NUM_BATCHES][NUM_WIN][TAPS];
  logic signed [DATA_W-1:0] ker [NUM_KERNELS][TAPS];
  int out_cnt [NUM_KERNELS];
  int errors;

  systolic_array #(
    .DATA_W      (DATA_W),
    .ACC_W       (ACC_W),
    .NUM_WIN     (NUM_WIN),
    .NUM_KERNELS (NUM_KERNELS)
  ) dut (
    .clk       (clk),
    .rst_n     (rst_n),
    .pix_in    (pix_in),
    .k_in      (k_in),
    .k_first   (k_first),
    .valid_in  (valid_in),
    .done_in   (done_in),
    .acc_out   (acc_out),
    .acc_valid (acc_valid)
  );

  always #5 clk = ~clk;

  initial begin
    for (int b = 0; b < NUM_BATCHES; b++) begin
      for (int i = 0; i < NUM_WIN; i++) begin
        for (int tap = 0; tap < TAPS; tap++) begin
          win[b][i][tap] = DATA_W'(((b * 13 + i * 5 + tap * 3) % 15) - 7);
        end
      end
    end

    ker[0] = '{-1,  0,  1, -2,  0,  2, -1,  0,  1};
    ker[1] = '{ 1,  2,  1,  0,  0,  0, -1, -2, -1};
    ker[2] = '{-4, -3, -2, -1,  0,  1,  2,  3,  4};

    $timeformat(-9, 0, " ns", 6);

    rst_n    = 1'b0;
    k_in     = '0;
    k_first  = '0;
    valid_in = '0;
    done_in  = '0;
    pix_in   = '0;
    errors   = 0;
    for (int ch = 0; ch < NUM_KERNELS; ch++) out_cnt[ch] = 0;

    repeat (2) @(negedge clk);
    rst_n = 1'b1;

    for (int t = 0; t < NUM_BATCHES * TAPS + NUM_WIN + NUM_KERNELS; t++) begin
      @(negedge clk);

      for (int ch = 0; ch < NUM_KERNELS; ch++) begin
        int tk;
        tk = t - ch;
        if (tk >= 0 && tk < NUM_BATCHES * TAPS) begin
          valid_in[ch] = 1'b1;
          k_first[ch]  = ((tk % TAPS) == 0);
          k_in[ch]     = ker[ch][tk % TAPS];
        end else begin
          valid_in[ch] = 1'b0;
          k_first[ch]  = 1'b0;
          k_in[ch]     = '0;
        end
      end

      for (int i = 0; i < NUM_WIN; i++) begin
        int ti;
        ti = t - i;
        if (ti >= 0 && ti < NUM_BATCHES * TAPS) begin
          int b_idx;
          int tap_idx;
          b_idx      = ti / TAPS;
          tap_idx    = ti % TAPS;
          pix_in[i]  = win[b_idx][i][tap_idx];
          done_in[i] = (tap_idx == TAPS - 1);
        end else begin
          pix_in[i]  = '0;
          done_in[i] = 1'b0;
        end
      end

      @(posedge clk);
      #1;

      $display("t=%t | k_1st=%b valid=%b | acc_valid=%b | acc_out=(%5d, %5d, %5d)",
               $time, k_first, valid_in, acc_valid,
               $signed(acc_out[0]), $signed(acc_out[1]), $signed(acc_out[2]));

      for (int ch = 0; ch < NUM_KERNELS; ch++) begin
        if (acc_valid[ch]) begin
          int exp_val;
          int b_idx;
          int w_idx;
          b_idx = out_cnt[ch] / NUM_WIN;
          w_idx = out_cnt[ch] % NUM_WIN;
          exp_val = 0;
          for (int tap = 0; tap < TAPS; tap++)
            exp_val += win[b_idx][w_idx][tap] * ker[ch][tap];
          if ($signed(acc_out[ch]) !== exp_val) begin
            $display("ERROR: K%0d batch=%0d win=%0d got %0d expected %0d",
                     ch, b_idx, w_idx, $signed(acc_out[ch]), exp_val);
            errors++;
          end
          out_cnt[ch]++;
        end
      end
    end

    for (int ch = 0; ch < NUM_KERNELS; ch++) begin
      if (out_cnt[ch] !== NUM_BATCHES * NUM_WIN) begin
        $display("ERROR: K%0d produced %0d outputs, expected %0d", ch, out_cnt[ch], NUM_BATCHES * NUM_WIN);
        errors++;
      end
    end

    if (errors == 0)
      $display("tb_sys_g PASS");
    else
      $display("tb_sys_g FAIL (%0d errors)", errors);

    $finish;
  end

endmodule