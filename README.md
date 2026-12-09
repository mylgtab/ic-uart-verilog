# UART 8N1 数字设计（复试项目 B）

基于 Verilog 的 UART 收发器：发送、接收、回环顶层 + 自检 testbench。

## 结构

```
rtl/uart_tx.v    发送器（8N1，参数化分频）
rtl/uart_rx.v    接收器（中点采样，起始位毛刺过滤）
rtl/uart_top.v   回环顶层（TX 接 RX）
tb/tb_uart.v     自检 testbench：发 4 字节，比对回环结果
sim/run.ps1      一键编译 + 仿真
docs/            设计说明、波形、面积/时序讨论
```

## 运行

```powershell
powershell -ExecutionPolicy Bypass -File sim/run.ps1
```

预期输出：`RESULT: PASS`。

## 参数

- `CLKS_PER_BIT`：分频系数。50 MHz 时钟、115200 波特率时取 434。
- 帧格式：1 起始位 + 8 数据位（LSB 先发）+ 1 停止位。

## 待做（复试前）

- [x] 加奇偶校验位（PARITY=0/1/2：无/偶/奇）
- [ ] 加 FIFO 缓冲
- [ ] 综合/时序：用 yosys 生成门级网表，报告 LUT/FF 数量
- [ ] 波形截图（gtkwave）写进 docs/
- [ ] 写一篇 4–6 页小论文：设计 + 验证 + 资源/时序结果


## 三种校验模式（已验证）

```powershell
iverilog -g2012 -P tb_uart.PARITY=0 -o sim/p0.vvp rtl/*.v tb/*.v ; vvp sim/p0.vvp
iverilog -g2012 -P tb_uart.PARITY=1 -o sim/p1.vvp rtl/*.v tb/*.v ; vvp sim/p1.vvp
iverilog -g2012 -P tb_uart.PARITY=2 -o sim/p2.vvp rtl/*.v tb/*.v ; vvp sim/p2.vvp
```

三种模式均 `PASS`（104 字节：4 固定 + 100 随机）。


## 16× 过采样接收机（附加模块）

```
rtl/uart_rx_os.v   每 bit 采 16 次、多数表决
rtl/uart_top_os.v  回环顶层（过采样版）
tb/tb_uart_os.v    自检测试（CLKS_PER_BIT=64）
```

运行：

```powershell
iverilog -g2012 -P tb_uart_os.PARITY=0 -o sim/os.vvp rtl/uart_tx.v rtl/uart_rx_os.v rtl/uart_top_os.v tb/tb_uart_os.v
vvp sim/os.vvp
```

结果：`PARITY=0/1` 均 PASS（104 字节）。

**注意**：`CLKS_PER_BIT` 必须能被 `OVERSAMPLE` 整除（例：64/16=4）。


## 综合结果

`docs/synth_report.md`：通用门级映射下 **72 个触发器、543 个组合门**。

```powershell
pip install yowasp-yosys
powershell -ExecutionPolicy Bypass -File sim/synth.ps1
```


## TX FIFO（突发写入）

```
rtl/fifo_sync.v       同步 FIFO（深度 16，可参数化）
rtl/uart_tx_fifo.v    发送器 + FIFO 前端
rtl/uart_top_fifo.v   回环顶层（FIFO 版）
tb/tb_uart_fifo.v     突发写入 16 字节，回环比对
```

结果：`PARITY=0/1` 均 PASS（16 字节，每时钟写一个，FIFO 自动排出）。

```powershell
iverilog -g2012 -P tb_uart_fifo.PARITY=0 -o sim/fifo.vvp rtl/fifo_sync.v rtl/uart_tx.v rtl/uart_rx.v rtl/uart_tx_fifo.v rtl/uart_top_fifo.v tb/tb_uart_fifo.v
vvp sim/fifo.vvp
```


## 自适应过采样接收机（论文主线）

```
rtl/uart_rx_adapt.v   起始位采 16 点估噪声 → 每帧在 1×/4×/16× 中选择
rtl/uart_top_adapt.v  回环顶层
tb/tb_uart_adapt.v    104 字节自检（干净信道 → mode=0 即 1×）
```

结果：`PARITY=0/1` 均 PASS；干净信道自动选 1×，与 Monte-Carlo 预测一致。

综合：自适应版 **89 个触发器**（1× 版 72 个，+24%），组合门约 700。


## 噪声自适应的确定性测试

`tb/tb_uart_noise.v`：直接驱动接收端，起始位 16 个采样点里人为加入高电平噪声。
接收机应自动把采样模式从 1× 升到 4×/16×，且负载字节仍正确。

```
PARITY=0/1/2 均 PASS：mode 自动升档，data=0xA5 正确
```
