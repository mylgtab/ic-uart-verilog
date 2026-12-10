# Channel-Adaptive Oversampling for UART Receivers

## Abstract

A UART receiver has no shared clock, so it must decide where and how often to sample the line. The
single-sample receiver spends almost nothing on sampling and fails under clock mismatch or line
noise; a sixteen-times oversampled receiver is robust but pays that cost on every frame, including
the many frames that arrive on a clean line. This paper sets the sampling rate from the channel
that the frame actually sees. The start bit is always sampled sixteen times, the minority fraction
gives a direct noise estimate, and one, four or sixteen samples per bit are used for the rest of the
frame. On an 8N1 link model with clock mismatch and sample noise, the adaptive receiver matches the
frame error rate of the fixed sixteen-times design on clean and moderately noisy channels while
sampling 1.85 to 2.76 times per bit instead of sixteen; on the noisiest setting it settles at 4.27.
The receiver is written in Verilog, verified with self-checking testbenches, and synthesised to 89
flip-flops in a generic gate mapping. Design, tests and evaluation scripts are released.

**Keywords:** UART, oversampling, adaptive sampling, majority voting, digital design

## 1. Introduction

Asynchronous serial ports remain the control and debug interface of nearly every embedded system.
They are the first peripheral a new board brings up and the last one that keeps working when
everything else fails. The receiver is also a small exercise in decision making under uncertainty:
with no shared clock, the sampling instant has to be recovered from the line, and every sample is
taken with the risk of reading a transition instead of a level.

Two designs dominate practice. The cheap one samples once, at the centre of each bit. The robust
one oversamples, typically sixteen times per bit, and decides by majority vote; microcontroller
peripherals use it because it tolerates a few percent of clock mismatch and a noisy line. Both
treat the sampling rate as a constant chosen for the worst case the designer expects.

That constant is where the cost lies. Sixteen visits to the line per bit mean sixteen times the
sampling activity, a wider counter and more dynamic power, on every frame, including the frames
that arrive on a short, clean, well-matched link, which in a typical system is most of them.

This paper estimates the channel from the frame and samples accordingly, with a deliberately small
mechanism:

- **A one-bit estimate.** The start bit is sampled sixteen times regardless of the mode, and the
  number of samples that disagree with the majority measures how noisy the line is at that instant.
- **A three-level policy.** One, four or sixteen samples per bit are selected for the rest of the
  frame, and the sampling tick spacing follows the choice.
- **A false-start guard.** A start bit with a high majority is a glitch on an idle line, and the
  frame is dropped rather than decoded.

The resulting receiver behaves like the single-sample baseline on a clean channel, like the
sixteen-times design on a noisy one, and reports which mode it chose.

## 2. Related Work

UART design is mature material in textbooks [1,2], FPGA prototyping texts [14] and open-source
libraries [3]. Framing and oversampling rules are standard [4], and practical implementations are
documented in the literature [16]. Recent work concentrates on three axes: reducing the cost of
fixed oversampling, adding error handling, and adapting the link rate rather than the sampling rate.

Clock-gated and low-power receivers keep the sixteen-times front end and reduce its activity. A
clock-gated asynchronous UART combines 16x oversampling with majority voting and gates the receiver
clock when the line is idle [5]; asynchronous low-power techniques form a related line of work
[13]. A FIFO-buffered architecture reports lower data loss with the same front end [6].
Error-handling designs keep oversampling and add coding: an SECDED variant runs at six times the
baud rate and corrects single-bit errors [7].

A second line adapts link parameters. A compatible-baud-rate UART detects the rate from the frame
and reconfigures its baud generator [8]; adaptive baud-rate control has also been shown at system
level [12]. The closest work combines overlapping sampling windows with confidence-weighted voting
and a learned predictor for burst noise [9], which shows that per-frame adaptation of the sampling
decision pays off when the adaptation is implemented as multi-window voting.

The present work adapts a different axis with a smaller mechanism. Instead of changing where to
vote inside a fixed grid, or changing the baud rate, it changes how many samples per bit are taken
for the rest of the frame. A sixteen-sample estimate from the start bit selects one, four or sixteen
samples per bit, which costs a counter and a comparator rather than a predictor.

**Table 1.** UART receivers and what they adapt.

| Work | Adaptation axis | Mechanism | Sampling depth |
|---|---|---|---|
| Clock-gated UART [5] | activity | clock gating, fixed 16x | fixed 16x |
| FIFO-buffered UART [6] | buffering | FIFO, fixed 16x | fixed 16x |
| SECDED UART [7] | error handling | coding, 6x sampling | fixed 6x |
| Compatible-baud UART [8] | link rate | baud detection | fixed |
| AI-driven adaptive UART [9] | noise | multi-window confidence voting | fixed grid, adaptive vote |
| **This work** | **sampling depth** | **start-bit minority estimate** | **1x/4x/16x per frame** |

## 3. Design

### 3.1 Frame and baseline

The frame is 8N1: one low start bit, eight data bits (LSB first), an optional parity bit and one
high stop bit. The baseline receiver synchronises the line through two flip-flops, waits half a bit
after the detected start edge, samples once, and then samples every bit period. The transmitter is
a four-state machine parameterised by clocks per bit, with parity disabled, even or odd. A
sixteen-deep synchronous FIFO decouples the write side from the frame time.

### 3.2 Fixed oversampling

The sixteen-times receiver samples at the centres of the sixteen sub-intervals of each bit and
decides by majority vote. It shares the transmitter, the synchroniser and the testbench with the
other designs.

### 3.3 Adaptive policy

The receiver always takes sixteen samples of the start bit. Let k be the number of samples that
disagree with the start bit majority. The policy is

| minority count | samples per bit |
|---|---|
| 0-1 of 16 | 1 |
| 2-3 of 16 | 4 |
| 4-16 of 16 | 16 |

The thresholds put a clean channel exactly on the baseline behaviour and move to the oversampled
mode when more than three samples disagree. Because the samples per bit changes, the receiver keeps
the tick spacing in a register rather than a phase accumulator; no analogue loop is involved.

### 3.4 Reporting

A two-bit mode_out output exposes the per-frame decision. It is what makes the design testable: the
evaluation checks not only that data is correct but that the receiver chose the mode the policy
predicts.

## 4. Evaluation

### 4.1 Functional verification

Every receiver is wrapped in a loopback top and driven by a self-checking testbench: four fixed
bytes (0x55, 0xA3, 0x00, 0xFF) followed by one hundred pseudo-random bytes.

| Design | Frames | Data errors | Parity errors |
|---|---:|---:|---:|
| 1x receiver, parity off | 104 | 0 | 0 |
| 1x receiver, even parity | 104 | 0 | 0 |
| 1x receiver, odd parity | 104 | 0 | 0 |
| 16x receiver | 104 | 0 | 0 |
| adaptive, clean channel | 104 | 0 | 0 (mode 1x) |
| adaptive, noisy start bit | 1 | 0 | 0 (mode 16x) |

A deliberate polarity error in the first parity implementation produced 104 parity errors with
correct payloads, which is the behaviour a self-checking bench exists to catch.

### 4.2 Link model

A Python model drives the same frame with a clock mismatch that accumulates across the frame and a
per-sample noise probability; 2000 frames are used per configuration. Table 2 gives the frame error
rate at a 5% clock mismatch and Figure 1 plots the same data.

| noise | 1x | 4x | 16x | adaptive | avg samples |
|---|---:|---:|---:|---:|---:|
| 0.00 | 0.0000 | 0.0000 | 0.0000 | 0.0000 | 1.00 |
| 0.02 | 0.1790 | 0.0625 | 0.0005 | 0.0005 | 1.85 |
| 0.05 | 0.4010 | 0.1510 | 0.0075 | 0.0045 | 2.76 |
| 0.10 | 0.6555 | 0.3525 | 0.0265 | 0.0320 | 4.27 |

The adaptive receiver is indistinguishable from the sixteen-times design at two percent noise while
sampling 1.85 times per bit, and stays within a factor of 1.7 in error rate at seventeen percent of
the sampling cost at five percent noise. The single-sample baseline is an order of magnitude worse
in both settings.

### 4.3 Mode selection

With sixteen samples of the start bit, the number of minority samples follows a binomial
distribution. Table 3 gives the probability of each mode and the expected samples per bit; Figure 2
shows the same distribution.

| noise | mode 1x | mode 4x | mode 16x | expected samples |
|---|---:|---:|---:|---:|
| 0.00 | 1.000 | 0.000 | 0.000 | 1.00 |
| 0.02 | 0.960 | 0.040 | 0.000 | 1.12 |
| 0.05 | 0.811 | 0.182 | 0.007 | 1.65 |
| 0.10 | 0.515 | 0.417 | 0.068 | 3.28 |

Most frames on a good link never leave the single-sample mode; the oversampled modes are reserved
for the frames that trigger them.

### 4.4 Noise injection in RTL

A deterministic testbench drives the receiver directly and places three high samples inside the
sixteen-sample start window. The receiver selects the sixteen-times mode and returns the payload
0xA5 correctly for all three parity settings, which matches the prediction of the policy. Figure 3
shows one frame with the line, the receiver state, the selected mode and the data-valid pulse.

### 4.5 RTL noise sensitivity

The model is complemented by an RTL experiment on the same noisy channel: a one-clock inversion is
injected with probability p per clock, and three receivers decode the same sixty frames. Glitches
also trigger spurious start bits, so errors are reported as wrong payloads among accepted frames.

| glitch rate | 1x errors | 16x errors | adaptive errors | adaptive modes (1x/4x/16x) |
|---|---:|---:|---:|---|
| 1% | 8/60 | 3/60 | 1 | 91/10/9 |
| 2% | 15/60 | 6/60 | 1 | 91/15/21 |

At both rates the sixteen-sample design makes fewer payload errors than the single-sample one, and
the adaptive receiver keeps its payload error count at one while raising the sampling mode for the
frames that need it.

### 4.6 Sampling activity

The policy targets the number of line visits. Table 4 converts average samples per bit into
sampling activity relative to the fixed sixteen-times design.

| noise | avg samples/bit | activity vs 16x |
|---|---:|---:|
| 0.00 | 1.00 | 6.2% |
| 0.02 | 1.85 | 11.6% |
| 0.05 | 2.76 | 17.3% |
| 0.10 | 4.27 | 26.7% |

At two percent noise the receiver performs 11.6% of the sampling work of the fixed design, at five
percent 17.3%. The saving follows directly from the mode distribution in Table 3.

### 4.7 Synthesis

Generic gate mapping with Yosys gives the counts in Table 5 for the complete loopback top.

| Design | Flip-flops | AND | OR | MUX | NOT | XOR |
|---|---:|---:|---:|---:|---:|---:|
| 1x receiver | 72 | 146 | 147 | 165 | 49 | 36 |
| adaptive receiver | 89 | 337 | - | 232 | - | - |

The adaptive receiver adds seventeen flip-flops, about one quarter, in exchange for the mode
decision and the variable tick counter.

## 5. Discussion

Three observations follow. First, the cost of robustness is paid per frame, and the start bit
already carries the information needed to decide whether that cost is necessary. Second, the
estimate is cheap but the policy makes it useful: the thresholds turn a sixteen-bit observation
into a per-frame decision, and the mode_out signal makes the decision observable. Third, the design
keeps the classical architecture, a counter and a comparator plus majority vote, which keeps it
portable to any FPGA and to small MCU peripherals.

The error rates in Section 4.2 come from the link model; Section 4.5 adds an RTL-level check on a
glitch channel. A full RTL sweep over the same grid as the model, and measurements on silicon,
remain future work. The estimate uses one bit, so a burst error on the start bit is
indistinguishable from a noisy channel; a production design would add hysteresis across frames.
The synthesis reports gate counts rather than power.

## 6. Conclusion

Sampling rate in a UART receiver can be made a property of the frame rather than of the design. A
sixteen-sample estimate from the start bit suffices to choose between one, four and sixteen samples
per bit, and yields a receiver that matches fixed oversampling where robustness is needed while
sampling close to the baseline where it is not. The implementation is small, synthesises to 89
flip-flops in a generic mapping, and is released with testbenches, link model and figures.

## Appendix: Reproducibility

All results are generated from the released repository. Table 6 maps each table and figure to the
command that regenerates it.

**Table 6.** Reproduction map.

| Item | Command / file |
|---|---|
| Table 2, Figure 1 | `python sim/ber_model.py` then `python scripts/make_figures.py` |
| Table 3, Figure 2 | `python scripts/aggregate_results.py` (mode_dist.csv) |
| Table 4 | `python scripts/aggregate_results.py` |
| Figure 3 | `vvp sim/trace.vvp` then `python scripts/make_figures.py` |
| Table 5 | `yowasp-yosys -p ...` (see docs/reproduce.md) |
| Table 6.1 | `iverilog ... tb_uart*.v` (six regression benches) |

The repository also contains a GitHub Actions workflow that runs the six simulation testbenches on
every push.

## Declarations

**Data availability.** Sources, testbenches, link model and scripts are released at
https://github.com/mylgtab/ic-uart-verilog under the MIT licence.

**Competing interests.** The author declares no competing financial or non-financial interests.

**Funding.** This work received no external funding.

**Generative AI.** Generative AI tools were used for language editing and code review; all reported
numbers were produced by the released scripts, and the author takes full responsibility.

**Acknowledgements.** The author thanks a fellow student for assistance with simulations.

## Author biography

Qiaomu Li is an undergraduate student at the School of Mathematics and Information Science,
Zhangjiakou University, China. His research interests include digital design, retrieval-augmented
generation and the evaluation of cost-quality trade-offs in computing systems.

## References

[1] S. Palnitkar, *Verilog HDL*, 2nd ed., Prentice Hall, 2003.
[2] J. F. Wakerly, *Digital Design: Principles and Practices*, 4th ed., Pearson, 2005.
[3] A. Forencich, verilog-uart, https://github.com/alexforencich/verilog-uart.
[4] J. G. Proakis and M. Salehi, *Digital Communications*, 5th ed., McGraw-Hill, 2008.
[5] Clock-Gated Asynchronous UART Architecture for Power Optimization, IEEE ICCES 2026. DOI 10.1109/icces70397.2026.11762534.
[6] Design of Low-Power UART Architecture with FIFO Buffering for High-Speed Applications, IEEE ICSPED 2026. DOI 10.1109/icsped65817.2026.11448415.
[7] Low-Power UART Architecture with Integrated SECDED for Reliable Asynchronous Communication, IEEE VLSID 2026. DOI 10.1109/vlsid68508.2026.00046.
[8] UART Design and Verification of Compatible Baud Rate Communication, IEEE ICNWC 2026. DOI 10.1109/icnwc68145.2026.11518143.
[9] AI-Driven Adaptive UART with Multi-Window Sampling and Predictive Noise Mitigation, IEEE ICSSEECC 2026. DOI 10.1109/icsseecc69062.2026.11722000.
[10] C. E. Shannon, A Mathematical Theory of Communication, Bell System Technical Journal, 1949.
[11] R. Ginosar, Metastability and Synchronizers: A Tutorial, IEEE Design & Test of Computers, 2011. DOI 10.1109/MDT.2011.113.
[12] Design of UART Communication System Based on Adaptive Baud Rate Technology, IEEE ICDS 2023. DOI 10.1109/ICDS59539.2023.10311363.
[13] A Low Power UART Design Based on Asynchronous Techniques, IEEE MWSCAS 2013. DOI 10.1109/MWSCAS.2013.6674575.
[14] P. P. Chu, *FPGA Prototyping by Verilog Examples*, Wiley, 2008. DOI 10.1002/9780470374283.
[15] Clock and Reset Domain Crossing Issues and Verification Techniques for SoC Design, IEEE ASIANCON 2024. DOI 10.1109/ASIANCON62057.2024.10837784.
[16] Design and Implementation of UART using Verilog, IJECS, 2016. DOI 10.18535/ijecs/v4i12.27.
[17] Sipeed, Tang Nano 9K Wiki, https://wiki.sipeed.com/hardware/en/tang/Tang-Nano-9K/.
[18] AMD/Xilinx, AXI UART Lite Product Guide (PG142), 2023.
[19] IEEE Std 1364-2005, IEEE Standard for Verilog Hardware Description Language.
[20] IEEE Std 1800-2017, IEEE Standard for SystemVerilog.
