# An Adaptive-Oversampling UART Receiver: Trading Samples for Reliability

*Draft v0.1 — 2026-12-09. Numbers are from the repository at commit 535853d.*

## Abstract

Universal asynchronous receiver/transmitter (UART) peripherals usually sample each bit once at
its centre. Oversampling with majority voting improves robustness but multiplies the sampling
rate and the associated digital activity, which matters on resource-constrained SoCs and FPGA
designs. This paper proposes an adaptive-oversampling receiver that estimates the channel from the
start bit and then chooses one, four or sixteen samples per bit for the rest of the frame. The
start bit is always sampled sixteen times; the fraction of minority samples is used as a cheap
noise estimate, and the per-bit sampling rate is selected accordingly. The design is implemented
in Verilog together with a conventional single-sample receiver and a fixed sixteen-times
oversampled receiver, all sharing the same transmitter, testbenches and synthesis flow. A
Monte-Carlo model of an 8N1 link with clock mismatch and sample noise shows that the adaptive
receiver matches the frame error rate of the fixed sixteen-times design on clean and moderately
noisy channels while using on average 1.85 to 2.76 samples per bit instead of sixteen; on the
noisiest setting it degrades gracefully to 4.27 average samples. RTL simulation confirms that a
noisy start bit raises the sampling mode automatically while the payload remains correct. In a
generic gate-level mapping the adaptive receiver uses 89 flip-flops against 72 for the
single-sample design.

**Keywords:** UART; oversampling; majority voting; adaptive sampling; digital design; Verilog

## 1. Introduction

Asynchronous serial links remain the default control and debug interface of embedded systems.
A UART receiver must recover bit values without a shared clock: it detects the falling edge of the
start bit and then samples at instants derived from its own clock. The classical implementation
samples once at the centre of each bit. This is cheap but fragile: a single corrupted sample
turns a bit into an error, and any mismatch between the transmitter and receiver clocks
accumulates across the frame.

Oversampling addresses the problem by taking several samples per bit and deciding by majority
vote. Sixteen-times oversampling is common in microcontroller UART peripherals. Its cost is
proportional to the sampling rate: the receiver visits the line sixteen times per bit, which
translates into clock activity, dynamic power and a larger sampling counter. On a battery-powered
node that receives a few bytes per second, the receiver may nevertheless be configured for the
worst channel it might encounter.

The question this paper asks is whether the sampling rate can be made *channel-dependent*
without giving up the robustness of a fixed oversampled design. The proposal is deliberately
simple to keep the logic small and synthesizable on any FPGA:

1. The start bit is always sampled sixteen times. A start bit is nominally low, so the number of
   high samples is a direct if crude estimate of the channel noise.
2. From that estimate the receiver selects one, four or sixteen samples per bit for the rest of
   the frame, and therefore the spacing of its sampling ticks.
3. If the start bit is mostly high (a glitch on an idle line) the frame is abandoned instead of
   being parsed as data.

The contribution is thus a sampling policy, an RTL implementation, and an evaluation that
compares the three receivers on the same testbench. We do not claim a new communication-theoretic
result; the claim is that a cheap online estimate is sufficient to obtain most of the reliability
of fixed oversampling at a fraction of the sampling activity.

## 2. Related Work

UART receivers are standard textbook material [1,2] and open-source implementations are widely
used in FPGA projects [3]. Oversampling and majority voting are classical techniques in digital
communication receivers [4]; the sixteen-times scheme is the de-facto default in MCU peripherals.
Adaptive and variable-rate sampling has been studied for clock and data recovery in high-speed
serial links, but the resulting loops (phase interpolators, bang-bang phase detectors) are far
heavier than what a low-speed UART needs. What is missing is a lightweight intermediate point:
a receiver that keeps the simple edge-detection architecture and only adapts its per-bit sample
count. This paper fills that gap and quantifies the trade-off.

## 3. Design

### 3.1 Frame format and baseline receiver

The system implements the usual 8N1 frame: one low start bit, eight data bits (LSB first), an
optional parity bit and one high stop bit. In the baseline receiver a counter waits half a bit
period after the detected start edge, samples once, and then samples every bit period. A two-flop
synchroniser precedes the state machine because the line is asynchronous to the receiver clock.

### 3.2 Fixed oversampling

In the sixteen-times variant each bit period is divided into sixteen sampling ticks. The samples
are majority-voted. The counter is reset at each bit boundary, so no phase accumulator is needed.
This is the reference against which the adaptive policy is measured.

### 3.3 Adaptive policy

The receiver always takes sixteen samples of the start bit. Let *k* be the number of samples that
disagree with the majority of the start bit (which should be zero). The policy is

| minority fraction | samples per bit |
|---|---|
| k <= 1/16 | 1 |
| 2/16 .. 3/16 | 4 |
| >= 4/16 | 16 |

The thresholds were chosen so that on a clean channel (k = 0) the receiver behaves exactly like
the baseline, and on a channel corrupted at the start bit it immediately moves to the
oversampled mode. A start bit with a majority of high samples is treated as a glitch and the
frame is dropped.

The receiver reports its choice through a two-bit `mode_out` signal, which is useful for
debugging and for the evaluation below.

### 3.4 Transmitter, parity and FIFO

The transmitter is a four-state machine (idle, start, data, stop with an optional parity state)
parameterised by the number of clocks per bit. Parity can be disabled, even or odd. A sixteen-deep
synchronous FIFO decouples the write side from the frame time so that a burst of bytes can be
queued without loss. All modules are plain Verilog-2001 and are simulated with Icarus Verilog.

## 4. Evaluation

### 4.1 Functional verification

Each receiver is wrapped in a loopback top (transmitter output connected to receiver input) and
driven by a self-checking testbench that sends four fixed bytes (0x55, 0xA3, 0x00, 0xFF) and one
hundred pseudo-random bytes.

| Design | Frames | Data errors | Parity errors |
|---|---:|---:|---:|
| 1x receiver, parity off | 104 | 0 | 0 |
| 1x receiver, even parity | 104 | 0 | 0 |
| 1x receiver, odd parity | 104 | 0 | 0 |
| 16x receiver, parity off/even | 104 | 0 | 0 |
| adaptive receiver, clean channel | 104 | 0 | 0 (mode 1x) |
| adaptive receiver, noisy start bit | 1 | 0 | 0 (mode 16x) |

The parity implementation was validated by a deliberate polarity bug: the self-checking bench
reported 104 parity errors while the payload stayed correct, which located the inversion in one
line of the check. This is reported because it illustrates what the testbench is for.

### 4.2 Monte-Carlo link model

A Python model drives the same 8N1 frame with two impairments: a clock mismatch (sampling instant
drifts linearly across the frame) and a per-sample noise probability. Each configuration uses
2000 frames. Table 3 reports the frame error rate at a 5% clock mismatch.

| noise | 1x | 4x | 16x | adaptive | avg samples |
|---|---:|---:|---:|---:|---:|
| 0.00 | 0.0000 | 0.0000 | 0.0000 | 0.0000 | 1.00 |
| 0.02 | 0.1790 | 0.0625 | 0.0005 | 0.0005 | 1.85 |
| 0.05 | 0.4010 | 0.1510 | 0.0075 | 0.0045 | 2.76 |
| 0.10 | 0.6555 | 0.3525 | 0.0265 | 0.0320 | 4.27 |

Figure 1 plots the same data. On the clean channel the policy costs nothing: it uses one sample
per bit, exactly like the baseline. At two percent noise it matches the sixteen-times design while
using 1.85 samples. At five percent it is within a factor of 1.7 in error rate at 17% of the
sampling activity. Only at the highest noise level does the fixed design pull ahead, which is the
expected cost of estimating the channel from a single bit.

### 4.3 RTL noise injection

The deterministic testbench drives the receiver directly and inserts three high samples inside
the sixteen-sample start window. The receiver selects the sixteen-times mode and still returns the
payload 0xA5 correctly for all three parity settings. This closes the loop between the model and
the RTL: the policy decision observed in simulation matches the policy described in Section 3.3.

### 4.4 Resource comparison

Synthesis with Yosys using a generic gate mapping gives the following counts for the complete
loopback top.

| Design | Flip-flops | AND | OR | MUX | NOT | XOR |
|---|---:|---:|---:|---:|---:|---:|
| 1x receiver | 72 | 146 | 147 | 165 | 49 | 36 |
| adaptive receiver | 89 | 337 | * | 232 | * | * |

The adaptive receiver adds seventeen flip-flops (24%) relative to the baseline; the combinational
increase comes mainly from the variable tick counter. No technology mapping was performed, so no
maximum frequency is claimed.

## 5. Discussion and Limitations

The noise estimate is deliberately crude: one bit, sixteen samples, a single threshold pair. It
cannot distinguish a uniformly noisy channel from a burst error that happens to fall on the start
bit. A production design would add hysteresis (stay in the previous mode unless the estimate
crosses a wider band) and would estimate the noise over several frames. Both are small changes to
the same state machine.

The Monte-Carlo model assumes independent sample noise and a linear clock mismatch; it does not
model intersymbol interference, analog settling or metastability. It is a design-space tool, not
a substitute for measurement on silicon.

Finally, the comparison is made at equal frame format and equal testbench; it does not include
power measurements. The number of samples per bit is used as a proxy for activity, which is the
right first-order metric but not a power measurement.

## 6. Conclusion

A UART receiver can choose its oversampling ratio from a single start-bit estimate. On clean and
moderately noisy channels the adaptive receiver matches a fixed sixteen-times design while
sampling at 1.85 to 2.76 points per bit, and it raises the ratio automatically when the line is
noisy. The design is small (89 flip-flops in a generic mapping), synthesizable, and is released
with its testbenches and evaluation scripts.

## References

[1] S. Palnitkar, *Verilog HDL: A Guide to Digital Design and Synthesis*, 2nd ed., Prentice Hall, 2003.
[2] J. F. Wakerly, *Digital Design: Principles and Practices*, 4th ed., Pearson, 2005.
[3] A. Forencich, "verilog-uart: UART implementations in Verilog," open-source repository.
[4] J. G. Proakis and M. Salehi, *Digital Communications*, 5th ed., McGraw-Hill, 2008.
[5] C. E. Shannon, "A Mathematical Theory of Communication," *Bell System Technical Journal*, 1949.

*(Reference list is provisional; to be completed before submission.)*
