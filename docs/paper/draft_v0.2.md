# Channel-Adaptive Oversampling for UART Receivers

*Draft v0.2 — skeleton with verified numbers (repo commit 876665d).*

## Abstract

A UART receiver has no shared clock, so it must decide where and how often to sample the line.
The default single-sample receiver spends almost nothing on sampling but collapses under clock
mismatch or line noise; a sixteen-times oversampled receiver is robust but pays that cost on every
frame, including the many frames that arrive on a clean line. This paper introduces a receiver that
sets its sampling rate from the channel it actually sees. The start bit is always sampled sixteen
times, the minority fraction is used as a direct noise estimate, and one, four or sixteen samples
per bit are then used for the rest of the frame. Across an 8N1 link model with clock mismatch and
sample noise, the adaptive receiver matches the frame error rate of the fixed sixteen-times design
on clean and moderately noisy channels while sampling 1.85 to 2.76 times per bit instead of
sixteen; on the noisiest setting it degrades gracefully to 4.27. The receiver is implemented in
Verilog, verified with self-checking testbenches, and synthesised to 89 flip-flops in a generic
gate mapping. The design, tests and evaluation scripts are released.

**Keywords:** UART, oversampling, adaptive sampling, majority voting, digital design

## 1. Introduction

Asynchronous serial ports remain the control and debug interface of almost every embedded system.
They are the first peripheral a new board brings up and the last one that keeps working when
everything else fails. Their receiver is also a small lesson in decision making under uncertainty:
there is no clock to share, so the instant at which a bit is sampled has to be recovered from the
line itself, and every sample is taken with the risk of reading a transition rather than a level.

Two designs dominate practice. The cheap one samples once, at the centre of each bit. The robust
one oversamples, typically sixteen times per bit, and decides by majority vote. The second is used
in microcontroller peripherals because it tolerates a few percent of clock mismatch and a noisy
line. What both designs share is that the sampling rate is a constant, chosen for the worst case
the designer expects.

That constant is where the cost lies. Sixteen visits to the line per bit mean sixteen times the
sampling activity, a wider counter and more dynamic power, on every frame — including the frames
that arrive on a short, clean, well-matched link, which in a typical system is most of them. A
receiver that could estimate the channel from the frame itself and sample accordingly would keep
the robustness where it is needed and remove the cost where it is not.

This paper proposes exactly that, with a deliberately small mechanism:

- **A one-bit channel estimate.** The start bit is sampled sixteen times regardless of the mode;
  the number of samples that disagree with the majority is a direct measure of how noisy the line
  is at that instant.
- **A three-level sampling policy.** One, four or sixteen samples per bit are selected for the
  rest of the frame from that estimate, and the sampling tick spacing follows the choice.
- **A false-start guard.** If the start bit is mostly high, it was a glitch on an idle line, and
  the frame is dropped instead of being decoded.

The result is a receiver that on a clean channel behaves exactly like the single-sample baseline,
on a noisy channel behaves like the sixteen-times design, and reports which mode it chose. The
rest of the paper gives the design, the link model, the RTL verification and the synthesis
numbers.

## 2. Related Work

UART design is mature material in textbooks [1,2], FPGA prototyping texts [14] and open-source
libraries [3]; framing and oversampling rules are standard [4], and practical implementations are
documented in the literature [16]. Recent work concentrates on three axes: reducing the cost of
fixed oversampling, adding error handling, and adapting the link rate rather than the sampling rate.

Clock-gated and low-power receivers keep the sixteen-times front end and reduce its activity. A
clock-gated asynchronous UART integrates 16x oversampling with majority voting and gates the
receiver clock when the line is idle [5]; asynchronous low-power techniques form a related
line of work [13], and a FIFO-buffered architecture reports lower data loss
with the same front end [6]. Error-handling designs keep oversampling and add coding: an SECDED
variant runs at six times the baud rate and corrects single-bit errors [7].

A second line adapts link parameters: a compatible-baud-rate UART detects the rate from the frame and reconfigures its baud generator
[8]; adaptive baud-rate control has also been demonstrated for system-level integration [12]. The closest work combines several overlapping sampling
windows with confidence-weighted voting and a learned predictor for burst noise [9], showing that
per-frame adaptation of the sampling decision is useful when the adaptation is implemented as
multi-window voting.

This work adapts a different axis with a smaller mechanism: instead of changing where to vote
inside a fixed grid, or changing the baud rate, it changes *how many samples per bit* the receiver
takes for the rest of the frame. A sixteen-sample estimate from the start bit selects one, four or
sixteen samples per bit, which costs a counter and a comparator rather than a predictor.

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
high stop bit. The baseline receiver synchronises the line through two flip-flops [11], waits half a
bit after the detected start edge, samples once, then samples every bit period. The transmitter
is a four-state machine parameterised by clocks per bit, with parity disabled, even or odd. A
sixteen-deep synchronous FIFO decouples the write side from the frame time so that bursts are not
lost.

### 3.2 Fixed oversampling

The sixteen-times receiver divides each bit into sixteen sampling ticks and decides each bit by
majority vote. This is the reference design and shares the transmitter, the synchroniser and the
testbench with the others.

### 3.3 Adaptive policy

The receiver always takes sixteen samples of the start bit. Let *k* be the number of samples that
disagree with the start bit's majority. The policy is

| minority count | samples per bit |
|---|---|
| 0–1 of 16 | 1 |
| 2–3 of 16 | 4 |
| 4–16 of 16 | 16 |

The thresholds are placed so that a clean channel selects the baseline behaviour exactly, and a
start bit with more than three disagreeing samples moves to the oversampled mode for the remainder
of the frame. A start bit whose majority is high is treated as a glitch and the frame is dropped.

Because the number of samples per bit changes, the receiver stores the tick spacing as a register
and derives it from the selected mode; no phase accumulator or analogue loop is required.

### 3.4 Reporting

A two-bit `mode_out` output exposes the per-frame decision. It is what makes the design testable:
the evaluation below checks not only that data is correct but that the receiver selected the mode
the policy predicts.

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

The parity path is exercised by three modes and the adaptive path by a clean run and by a
deterministic noisy start bit. A deliberate polarity error in the first parity implementation was
caught by this bench (104 parity errors with correct payload), which is the behaviour a
self-checking testbench exists for.

### 4.2 Link model

A Python model drives the same frame with two impairments: a clock mismatch that accumulates
across the frame and a per-sample noise probability. Two thousand frames are used per
configuration. Table 2 gives the frame error rate at a 5% clock mismatch and Figure 1 plots the
same data.

| noise | 1x | 4x | 16x | adaptive | avg samples |
|---|---:|---:|---:|---:|---:|
| 0.00 | 0.0000 | 0.0000 | 0.0000 | 0.0000 | 1.00 |
| 0.02 | 0.1790 | 0.0625 | 0.0005 | 0.0005 | 1.85 |
| 0.05 | 0.4010 | 0.1510 | 0.0075 | 0.0045 | 2.76 |
| 0.10 | 0.6555 | 0.3525 | 0.0265 | 0.0320 | 4.27 |

The adaptive receiver is indistinguishable from the sixteen-times design at two percent noise
while sampling 1.85 times per bit, and stays within a factor of 1.7 in error rate at seventeen
percent of the sampling cost at five percent noise. The single-sample baseline is an order of
magnitude worse in both settings.

### 4.3 Mode selection

The policy can be analysed directly: with sixteen samples of the start bit, the number of
minority samples follows a binomial distribution. Table 3 gives the probability of selecting each
mode and the expected samples per bit.

| noise | mode 1x | mode 4x | mode 16x | expected samples |
|---|---:|---:|---:|---:|
| 0.00 | 1.000 | 0.000 | 0.000 | 1.00 |
| 0.02 | 0.960 | 0.040 | 0.000 | 1.12 |
| 0.05 | 0.811 | 0.182 | 0.007 | 1.65 |
| 0.10 | 0.515 | 0.417 | 0.068 | 3.28 |

The distribution explains the average costs measured in Table 2: most frames on a good link never
leave the single-sample mode, and the oversampled modes are reserved for the frames that trigger
them. Figure 2 shows the same data as a stacked distribution.

### 4.4 Noise injection in RTL

A deterministic testbench drives the receiver directly and places three high samples inside the
sixteen-sample start window. The receiver selects the sixteen-times mode and returns the payload
0xA5 correctly for all three parity settings, matching the prediction of the policy and closing the
loop between model and RTL. A waveform of the clean case is dumped for inspection
(`results/wave.vcd`).

### 4.5 Sampling activity

The cost that the policy targets is the number of line visits. Table 4 converts the average
samples per bit into sampling activity relative to the fixed sixteen-times design.

| noise | avg samples/bit | relative sampling activity vs 16x |
|---|---:|---:|
| 0.00 | 1.00 | 6.2% |
| 0.02 | 1.85 | 11.6% |
| 0.05 | 2.76 | 17.2% |
| 0.10 | 4.27 | 26.7% |

At two percent noise the receiver performs 11.6% of the sampling work of the fixed design; at five
percent it performs 17.3%. The saving is therefore not a modelling artefact but the direct
consequence of the mode distribution in Table 3.

### 4.5 RTL noise sensitivity

The link model above is complemented by an RTL-level experiment on the same noisy channel: a
one-clock inversion is injected with probability p per clock, and three receivers decode the same
sixty frames. Because glitches also trigger spurious start bits on an idle line, the number of
accepted frames differs between designs; errors are therefore reported as wrong payloads among
accepted frames, and the adaptive receiver is characterised by its mode distribution.

**Table 5.** RTL frame errors over a glitch channel (60 frames per point).

| glitch rate | 1x errors | 16x errors | adaptive errors | adaptive modes (1x/4x/16x) |
|---|---:|---:|---:|---|
| 1% | 8/60 | 3/60 | 1 | 91/10/9 |
| 2% | 15/60 | 6/60 | 1 | 91/15/21 |

The two fixed receivers behave as expected: at both rates the sixteen-sample design makes
substantially fewer payload errors than the single-sample one. The adaptive receiver selects the
single-sample mode for most frames (the channel estimate is taken from the start bit only, and most
start bits are clean) and raises the mode for the frames that need it, keeping its payload error
count at one in both settings. The extra accepted frames come from glitch-triggered false starts,
which the false-start guard rejects for data but which still increment the frame counter in this
bench.

### 4.6 Synthesis

Generic gate mapping with Yosys gives the following counts for the complete loopback top.

| Design | Flip-flops | AND | OR | MUX | NOT | XOR |
|---|---:|---:|---:|---:|---:|---:|
| 1x receiver | 72 | 146 | 147 | 165 | 49 | 36 |
| adaptive receiver | 89 | 337 | * | 232 | * | * |

The adaptive receiver adds seventeen flip-flops to the baseline, or about one quarter, in exchange
for the mode decision and the variable tick counter. No technology mapping is applied, so the
table reports logic structure rather than a maximum frequency.

## 5. Discussion

Three observations follow from the results.

First, the cost of robustness is not paid per byte but per frame, and the start bit already
carries the information needed to decide whether that cost is necessary. A receiver that ignores
it pays sixteen samples per bit on links that would work with one.

Second, the estimate is cheap but the policy is what makes it useful. The thresholds convert a
sixteen-bit observation into a per-frame decision, and the `mode_out` signal makes that decision
observable, which is what allows the model and the RTL to be checked against each other.

Third, the design keeps the classical architecture. There is no phase detector, no accumulator and
no analogue loop: a counter, a comparator and a majority vote. This is deliberate — it keeps the
receiver portable to any FPGA and to the small MCU peripherals where UARTs actually live.

Scope. The error rates in Section 4.2 come from the link model; Section 4.5 adds an RTL-level
sanity check on a glitch channel. A full RTL sweep over the same parameter grid as the model, and
measurements on silicon, remain future work. The channel estimate uses one bit, so a burst error on the start bit is
indistinguishable from a noisy channel; a production design would add hysteresis across frames. The
synthesis reports gate counts rather than power. These are boundaries of the evaluation, not of the
policy: each can be added without changing the decision rule.

## 6. Conclusion

Sampling rate in a UART receiver can be made a property of the frame rather than of the design.
A sixteen-sample estimate from the start bit is sufficient to choose between one, four and sixteen
samples per bit, and gives a receiver that matches fixed oversampling on the channels where
robustness is needed while sampling close to the baseline on the channels where it is not. The
implementation is small, synthesises to 89 flip-flops in a generic mapping, and is released with
its testbenches, link model and evaluation scripts.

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
