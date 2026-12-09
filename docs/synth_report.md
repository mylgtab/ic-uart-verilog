# 综合结果（Yosys，通用门级映射）

工具：`yowasp-yosys 0.71`（Python 包，无需安装完整 Yosys）
命令：

```powershell
yowasp-yosys -p "read_verilog -sv rtl/uart_tx.v rtl/uart_rx.v rtl/uart_top.v; hierarchy -top uart_top; flatten; proc; opt; fsm; opt; techmap; opt; stat"
```

## uart_top（8N1，无校验，CLKS_PER_BIT=434）

| 项目 | 数量 |
|---|---:|
| 触发器（DFF/DFFE） | **72** |
| AND | 146 |
| OR | 147 |
| MUX | 165 |
| NOT | 49 |
| XOR | 36 |
| **组合门合计** | **543** |

说明：

- 这是**通用门级映射**（AND/OR/MUX），不是某个工艺库的 LUT 数。
- 换成 FPGA 实现时，组合逻辑会被打包成 4/6 输入 LUT，数量会明显低于 543。
- 触发器 72 个，约等于「状态机 + 计数器 + 移位寄存器 + 同步器」的规模，符合预期。

## 可写进论文/复试的说法

- 「在通用门级映射下约 72 个寄存器、543 个组合门」
- 「未做工艺库映射，因此不报最高频率；FPGA 实现时可由时序约束给出 fmax」
- 对比 16× 过采样版本时，寄存器数量会增加（每个 bit 16 次采样计数）

## 复跑

```powershell
# 需要先 pip install yowasp-yosys
yowasp-yosys -p "read_verilog -sv rtl/uart_tx.v rtl/uart_rx.v rtl/uart_top.v; hierarchy -top uart_top; flatten; proc; opt; fsm; opt; techmap; opt; stat"
```


## 自适应接收机（uart_top_adapt）

| 项目 | 数量 |
|---|---:|
| 触发器（DFF/DFFE） | **89** |
| AND | 337 |
| MUX | 232 |
| 其余组合门 | 略 |

对比 1× 版本（72 FF）：自适应逻辑增加约 17 个触发器（+24%），
换来「按信道噪声动态选择采样数」。
