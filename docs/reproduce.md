# 复现指南

## 依赖

- Icarus Verilog 12（`iverilog` + `vvp`）
- Python 3.10+（仅 Monte-Carlo 模型与出图需要）

## 一、跑全部 RTL 测试

```bash
# 1x 回环，104 字节
iverilog -g2012 -o sim/a.vvp rtl/uart_tx.v rtl/uart_rx.v rtl/uart_top.v tb/tb_uart.v && vvp sim/a.vvp

# 奇偶校验三种模式
for p in 0 1 2; do
  iverilog -g2012 -P tb_uart.PARITY=$p -o sim/p$p.vvp rtl/uart_tx.v rtl/uart_rx.v rtl/uart_top.v tb/tb_uart.v
  vvp sim/p$p.vvp
done

# 16x 过采样
iverilog -g2012 -o sim/os.vvp rtl/uart_tx.v rtl/uart_rx_os.v rtl/uart_top_os.v tb/tb_uart_os.v && vvp sim/os.vvp

# 自适应接收机（干净 / 噪声起始位）
iverilog -g2012 -o sim/ad.vvp rtl/uart_tx.v rtl/uart_rx_adapt.v rtl/uart_top_adapt.v tb/tb_uart_adapt.v && vvp sim/ad.vvp
iverilog -g2012 -o sim/no.vvp rtl/uart_rx_adapt.v tb/tb_uart_noise.v && vvp sim/no.vvp

# FIFO 突发
iverilog -g2012 -o sim/f.vvp rtl/fifo_sync.v rtl/uart_tx.v rtl/uart_rx.v rtl/uart_tx_fifo.v rtl/uart_top_fifo.v tb/tb_uart_fifo.v && vvp sim/f.vvp
```

每条测试的结尾应为 `RESULT: PASS`。

## 二、误码率模型

```bash
python sim/ber_model.py     # 生成 results/ber_sweep.csv
```

## 三、综合

```bash
pip install yowasp-yosys
yowasp-yosys -p "read_verilog -sv rtl/uart_tx.v rtl/uart_rx.v rtl/uart_top.v; hierarchy -top uart_top; flatten; proc; opt; fsm; opt; techmap; opt; stat"
```

## 四、论文表格对应关系

| 论文表/图 | 数据来源 |
|---|---|
| 表 1 功能验证 | 一、各测试输出 |
| 表 2 误码率 | results/ber_sweep.csv |
| 图 1 BER | results/fig_ber.svg（由 CSV 生成）|
| 表 3 综合 | 三、stat 输出 |


## 五、图与表的重生成

```bash
pip install pillow
python scripts/make_figures.py     # results/fig_ber.png, fig_mode.png, fig_wave.png
python scripts/aggregate_results.py  # docs/paper/tables.md
```
