# UART Transmitter and Receiver (8N1) in SystemVerilog

[Open the interactive lab on GitHub Pages](https://thinh-2149.github.io/systemverilog-uart-8n1/)

Trace a start bit, eight LSB-first data bits, and a stop bit. Compare a valid frame with a framing error.

## Circuit behavior

The transmitter emits an idle high line, one low start bit, eight data bits least-significant bit first and one high stop bit. It accepts send only while idle. The receiver uses a two-flop synchronizer, qualifies the start at its midpoint, samples each subsequent bit near its midpoint and requires a high stop bit. The default is eight rising system-clock edges per bit. Use at least four clocks per bit. Reset is active-high and synchronous.

```text
Input byte → TX frame register → TX serial line
RX serial line → synchronizer → midpoint sampler → output byte and status
```

| Signal | Direction | Meaning |
| --- | --- | --- |
| clk, reset | Input | Rising-edge clock and active-high synchronous reset |
| send, data_in[7:0] | Input | Transmit request and byte, accepted when TX is idle |
| rx | Input | Incoming asynchronous serial line |
| tx, tx_busy | Output | Serial output and transmit-in-progress flag |
| data_out[7:0], rx_valid | Output | Received byte and one-cycle valid pulse |
| framing_error | Output | One-cycle flag for a low stop bit |

## Interactive lab

Step through the sampled serial frame and observe receive status. The invalid stop scenario records an externally driven RX frame.

## Reproduce verification

```sh
iverilog -g2012 -s test -o simulation rtl.sv test.sv
vvp simulation
yosys -p 'read_verilog -sv rtl.sv; synth -top circuit; check -assert; stat'
node build.cjs
```

Icarus Verilog checks the exact duration and level of each TX bit for all 256 loopback bytes. Two externally driven frames arrive without gaps. A low stop bit must raise framing_error and suppress rx_valid.

Open `dist/index.html` after building. The GitHub Actions verification artifact contains `trace.vcd`, `vectors.json`, and `synthesis.txt`.
