# Multi-Kernel CNN Hardware Accelerator

A SystemVerilog convolution accelerator that applies **3 kernels in parallel** to an input feature map using an **output-stationary 2D systolic array** fed by a chained im2col address generator.

| Parameter | Value |
|---|---|
| Input image | 5 x 5 (parameterised, `IMG_H` / `IMG_W`) |
| Kernels | 3 kernels, 3 x 3 each (`NUM_KERNELS`, `KERNEL_SZ`) |
| Sliding windows | 9 (3 x 3 output per kernel) |
| Data width | 16-bit signed |
| Accumulator | 36-bit signed, held inside each PE |
| PE array | 9 x 3 = 27 PEs (9 window rows x 3 kernel columns) |
| Activation | Optional ReLU on the output buffer (`EN_RELU`) |

## Architecture

![Multi-kernel CNN accelerator architecture](docs/architecture.png)

**Dataflow in one pass**

1. `im2col_ctrl` (FSM: `IDLE -> STREAM -> DRAIN`) starts the run and steps through the window start positions.
2. `im2col_addr_gen` (9 chained `mini_addr_gen`) produces row/col addresses for the 9 read ports of the image buffer, one port per window.
3. `img_buffer` returns the 9 pixels combinationally (0-cycle read latency).
4. `kernel_buffer` streams one weight per kernel per cycle. Kernel 1 and Kernel 2 are delayed by 1 and 2 cycles so the three PE columns stay skewed.
5. `systolic_array` MACs each window against each kernel (16b x 16b -> 36b). Pixels pass right, weights and control pass down, partial sums stay in the PE (output-stationary).
6. `output_buffer` takes 3 parallel write ports (one per kernel), applies optional ReLU and stores one OFM per kernel.

## Repository layout

```
rtl/   RTL sources
tb/    Testbenches
docs/  Architecture diagram
```

| File | Module | Role |
|---|---|---|
| `rtl/top.sv` | `cnn_top` | Top level, wires everything together |
| `rtl/control_block.sv` | `im2col_ctrl` | Control FSM |
| `rtl/im2col.sv` | `im2col_addr_gen` | Chained im2col address generation |
| `rtl/mini_add.sv` | `mini_addr_gen` | Per-port address generator (also used by the kernel buffer) |
| `rtl/reg.sv` | `img_buffer` | Input feature map memory + 9 read ports |
| `rtl/kernel_buffer.sv` | `kernel_buffer` | 3 kernels with skew registers |
| `rtl/PE.sv` | `pe` | Output-stationary MAC processing element |
| `rtl/SystolicArray.sv` | `systolic_array` | 9 x 3 PE grid with skewed done muxes |
| `rtl/output_reg.sv` | `output_buffer` | 3 OFMs with optional ReLU |

| Testbench | Covers |
|---|---|
| `tb/tb.sv` | Full `cnn_top` run, self-checks all 27 outputs |
| `tb/cnn_tb.sv` | Full `cnn_top` run with detailed per-cycle trace and read-back checks |
| `tb/tb_im2col.sv`, `tb/tb_imgbuff.sv`, `tb/tb_min_addr_gen_mini.sv` | Address generation and image buffer |
| `tb/tb_sya.sv`, `tb/tb_sys_g.sv` | Systolic array |

## Simulation

`tb/tb.sv` uses the default image and kernel contents loaded in the RTL and prints a cycle-stamped line for every output written. It was run with Verilator 5.54:

```bash
verilator --binary --timing -Wno-fatal --top-module tb_top_cnn \
  rtl/PE.sv rtl/SystolicArray.sv rtl/control_block.sv rtl/im2col.sv rtl/mini_add.sv \
  rtl/kernel_buffer.sv rtl/output_reg.sv rtl/reg.sv rtl/top.sv tb/tb.sv
./obj_dir/Vtb_top_cnn
```

Result: `PASS: All 27 outputs match expected values.` The same files also work in ModelSim/Questa.

## CPU vs accelerator: cycles for the same convolution

Workload: 5x5 image, three 3x3 kernels -> 3 x (3x3) outputs = 27 outputs x 9 MACs = **243 MACs**. Compute only, data already in memory.

| Implementation | Cycles | Basis |
|---|---|---|
| Scalar CPU, typical loop | ~1,000 - 1,500 | 4-6 instructions per MAC (2 loads, multiply, add, loop/index), 1 instruction per cycle |
| Ideal CPU / DSP | 243 | 1 MAC per cycle, no overhead |
| **This accelerator** | **~20** | Measured in simulation: start at cycle 1, first output at cycle 11, last output at cycle 21 |

The accelerator is about **12x faster than an ideal 1-MAC/cycle core** and roughly **50-75x faster than a typical scalar CPU loop**. The CPU figures are estimates under the stated assumptions, not measurements; the accelerator figure is from the simulation above.

Why: all 9 windows are computed at once (one per PE row) for all 3 kernels (one per PE column), so 27 MACs run per cycle at peak. A window needs 9 cycles to accumulate its 9 taps, so the first output appears after about 10 cycles, then outputs stream out one window per cycle.

## Memory efficiency

| | CPU (direct loops) | Accelerator |
|---|---|---|
| Pixel reads | 243 (one per MAC) | ~81 (each window pixel read once, shared by all 3 kernels) |
| Weight reads | 243 (one per MAC) | 27 (each weight read once, passed down the array) |
| **Total operand reads** | **486** | **~108 (about 4.5x fewer)** |
| Partial sums | Registers / stack spills | Stay in the 36-bit PE accumulator, never written out |
| Output writes | 27 | 27, one per kernel per cycle in parallel |

Efficiency comes from reuse: pixels are shared across kernels, weights across windows, and partial sums never leave the PE. The read counts for the accelerator follow from the architecture (9 read ports x 9 accumulation cycles, 3 kernels x 9 weights); they are not separately instrumented in the testbench.
