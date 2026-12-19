`timescale 1ns/1ps

module tb_sya;

  localparam int DATA_W      = 16;
  localparam int ACC_W       = 36;
  localparam int NUM_WIN     = 9;
  localparam int NUM_KERNELS = 3;
  localparam int TAPS        = 9;

  logic                                      clk = 1'b0;
  logic                                      rst_n;
  logic signed [NUM_WIN-1:0][DATA_W-1:0]     pix_in;
  logic signed [NUM_KERNELS-1:0][DATA_W-1:0] k_in;
  logic [NUM_KERNELS-1:0]                    k_first;
  logic [NUM_KERNELS-1:0]                    valid_in;
  logic [NUM_WIN-1:0]                        done_in;
  logic signed [NUM_KERNELS-1:0][ACC_W-1:0]  acc_out;
  logic [NUM_KERNELS-1:0]                    acc_valid;

  logic signed [DATA_W-1:0] win [NUM_WIN][TAPS];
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
    win[0] = '{ 1,  2,  3,  6,  7,  8, 11, 12, 13};
    win[1] = '{ 2,  3,  4,  7,  8,  9, 12, 13, 14};
    win[2] = '{ 3,  4,  5,  8,  9, 10, 13, 14, 15};
    win[3] = '{ 6,  7,  8, 11, 12, 13, 16, 17, 18};
    win[4] = '{ 7,  8,  9, 12, 13, 14, 17, 18, 19};
    win[5] = '{ 8,  9, 10, 13, 14, 15, 18, 19, 20};
    win[6] = '{11, 12, 13, 16, 17, 18, 21, 22, 23};
    win[7] = '{12, 13, 14, 17, 18, 19, 22, 23, 24};
    win[8] = '{13, 14, 15, 18, 19, 20, 23, 24, 25};

    ker[0] = '{1,  2,  3,  4,  5,  6,  7,  8,  9};
    ker[1] = '{2,  4,  6,  8, 10, 12, 14, 16, 18};
    ker[2] = '{3,  6,  9, 12, 15, 18, 21, 24, 27};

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

    for (int t = 0; t < TAPS + NUM_WIN + NUM_KERNELS; t++) begin
      @(negedge clk);

      for (int ch = 0; ch < NUM_KERNELS; ch++) begin
        valid_in[ch] = (t - ch >= 0 && t - ch < TAPS);
        k_first[ch]  = (t - ch == 0);
        k_in[ch]     = (t - ch >= 0 && t - ch < TAPS) ? ker[ch][t - ch] : '0;
      end

      for (int i = 0; i < NUM_WIN; i++) begin
        pix_in[i]  = (t - i >= 0 && t - i < TAPS) ? win[i][t - i] : '0;
        done_in[i] = (t - i == TAPS - 1);
      end

      @(posedge clk);
      #1;

      for (int ch = 0; ch < NUM_KERNELS; ch++) begin
        if (acc_valid[ch]) begin
          int exp_val;
          int w_idx;
          w_idx = out_cnt[ch];
          exp_val = 0;
          for (int tap = 0; tap < TAPS; tap++)
            exp_val += win[w_idx][tap] * ker[ch][tap];
          $display("t=%t | K%0d out[%0d][%0d] = %0d (expected %0d)",
                   $time, ch, w_idx / 3, w_idx % 3, $signed(acc_out[ch]), exp_val);
          if ($signed(acc_out[ch]) !== exp_val) errors++;
          out_cnt[ch]++;
        end
      end
    end

    for (int ch = 0; ch < NUM_KERNELS; ch++) begin
      if (out_cnt[ch] !== NUM_WIN) begin
        $display("ERROR: K%0d produced %0d outputs, expected %0d", ch, out_cnt[ch], NUM_WIN);
        errors++;
      end
    end

    if (errors == 0)
      $display("tb_sya PASS");
    else
      $display("tb_sya FAIL (%0d errors)", errors);

    $finish;
  end

endmodule