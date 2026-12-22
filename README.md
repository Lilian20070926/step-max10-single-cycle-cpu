# STEP-MAX10 单周期 CPU 上板工程

基于 GitHub 仓库 [`Lilian20070926/single-cycle-cpu`](https://github.com/Lilian20070926/single-cycle-cpu) 的 `main` 分支代码，适配小脚丫 STEP-MAX10 V2.0（Intel MAX 10 `10M08SCM153I7G`）。

原仓库是一个 8 条指令的 MIPS 风格单周期 CPU，**原本只用于仿真**：`cpu_top` 只有 `clk/rst`，imem/dmem 由 testbench 用 `$readmemh` 装载，没有板上 I/O。本工程在保留原 CPU 结构和指令行为的前提下，补了上板需要的存储初始化、单步时钟使能、按键/拨码/数码管/LED 顶层。

> 说明：但实际 `main` 分支 RTL 已经写完。本工程按实际代码评估和修改，没有依赖 README 的描述。
<img width="1900" height="2532" alt="4E40990F7272A8FC69FB259BD0835A63" src="https://github.com/user-attachments/assets/2669c27e-36c4-43d6-bb6c-d73e7f2b6ca4" />

---

## 1. 当前验证状态

### 原仓库仿真（ModelSim 2019.2）

原仓库自带测试全部通过：

| 测试 | 结果 |
|---|---|
| `tb_alu` | PASS，10 项 |
| `tb_ctrl` | PASS，12 项 |
| `tb_regfile` | PASS，5 项 |
| `prog1` | PASS，12 项 |
| `prog2` | PASS，5 项 |
| `t_rtype` | PASS，6 项 |
| `t_mem` | PASS，3 项 |
| `t_beq` | PASS，3 项 |
| `t_edge` | PASS，4 项 |

### 本工程仿真

- `sim/tb_cpu_hw.v`：验证 64 字存储器初始化、`ce=0` 停住、`ce` 单拍只走一条指令、连续运行到 halt 后寄存器/内存结果正确。**PASS**
- `sim/tb_board_top.v`：把消抖时间临时缩短到 1ms，验证 KEY1 单步、KEY2 连续运行、KEY4 复位、LED 和两位七段显示。**PASS**

### Quartus 编译（Quartus Prime Lite 25.1）

- 目标器件：`10M08SCM153I7G`
- 顶层：`board_top`
- 结果：**编译、布局布线、时序分析全部通过**
  - Logic elements：**3,624 / 8,064（45%）**
  - Dedicated logic registers：**2,683 / 8,064（33%）**
  - 使用引脚：35 / 112
  - 12MHz 下 worst-case setup slack：**52.379 ns**
  - 估算 Fmax：约 **32 MHz**
- 产物：`output_files/step_max10_cpu.sof`



---

## 2. 为什么把存储器改成 64 字

原仓库是 256 字 imem + 256 字 dmem，且都是**组合读**。在 MAX 10 上：

- M9K 是同步读存储器，直接替换会让取指/读数据多一拍，不再是严格的单周期；
- 用 `initial` 初始化的组合读 RAM 无法推断成 M9K，会落成逻辑/寄存器；
- 256×32 的数据存储器就要 8,192 个寄存器，超过 10M08 的 8,064 个，Quartus fit 失败。

实测（10M08；容量实验是在加 CE 之前测的，最终 64 字含 CE 版本为 3,624 LE）：

| 版本 | 资源 | 结果 |
|---|---|---|
| 256 字 | 综合 15,424 逻辑单元；fit 时 8,803 寄存器 | **fit 失败** |
| 128 字 | 6,035 / 8,064 LE（75%） | 能 fit |
| 64 字 | 3,550 / 8,064 LE（44%） | 能 fit（本工程基础上加单步后为 3,624 LE） |
| 32 字 | 1,999 / 8,064 LE（25%） | 能 fit |

当前 `prog1` 使用 17 个指令字、4 个数据字，64 字足够。本工程默认 64 字，保留一定余量；如需更多程序空间，可用 `tools/gen_mem.py --words 128` 再编译确认。

> 如果是 10M02 版本：之前试过 32 字版本，占用 1,985 / 2,304 LE（86%），能勉强 fit，余量很小；本工程按 10M08 交付。

---

## 3. 上板功能与操作方法

### 按键

| 按键 | 功能 |
|---|---|
| KEY4 | 复位 CPU（低有效） |
| KEY1 | 单步：每按一次，CPU 执行一条指令 |
| KEY2 | 按住时连续运行（按 12MHz 时钟执行）；松开后恢复单步 |
| KEY3 | 未使用 |

### 拨码开关

| 开关 | 功能 |
|---|---|
| SW4 (`sw[3]`) | 选择寄存器组：0 = `t0~t7`，1 = `s0~s7` |
| SW3~SW1 (`sw[2:0]`) | 在组内选择 8 个寄存器 |

显示：

- 8 个 LED：PC 的低 8 位
- 数码管 1：所选寄存器低 8 位的高半字节
- 数码管 2：所选寄存器低 8 位的低半字节

例如 `prog1` 跑完后：

| 拨码 SW4..SW1 | 显示寄存器 | 数码管应显示 |
|---|---|---|
| `0000` | t0 = 5 | `05` |
| `0001` | t1 = 3 | `03` |
| `0010` | t2 = 1 | `01` |
| `1000` | s0 = 8 | `08` |
| `1001` | s1 = 2 | `02` |
| `1010` | s2 = 1 | `01` |
| `1011` | s3 = 7 | `07` |
| `1100` | s4 = 1 | `01` |
| `1101` | s5 = 0 | `00` |
| `1110` | s6 = 1 | `01` |
| `1111` | s7 = 0 | `00` |

`prog1` 跑完并停在 `.halt` 时：

- PC = `0x3C`，LED 显示 `0x3C`
- `DM[3] = 8`
- 其余终态与 `test/prog1.expect` 一致

---

## 4. 更换程序 / 重新生成存储器

本工程没有用 MIF，而是用可综合的 `initial` 赋值生成 `imem.v/dmem.v`。要换程序：

```powershell
# 在工程根目录
python tools/gen_mem.py test/prog1.asm
# 或
python tools/gen_mem.py test/prog2.asm
```

脚本会：

1. 调用 `test/asm.py` 生成 `.imem.hex / .dmem.hex / .expect`
2. 生成 `rtl/imem.v` 和 `rtl/dmem.v`（默认 64 字）
3. 程序/数据超过 64 字会报错退出

然后重新编译 Quartus 工程即可。注意：`sim/tb_cpu_hw.v` 和 `sim/tb_board_top.v` 的期望值是针对 `prog1` 的；换成 `prog2` 后要改测试台或重新对应期望值。

---

## 5. 文件结构

```text
step-max10-single-cycle-cpu/
├─ README.md                    本文件
├─ step_max10_cpu.qpf           Quartus 工程
├─ step_max10_cpu.qsf           引脚约束、文件列表
├─ step_max10_cpu.sdc           12MHz 时序约束
├─ make_quartus_project.tcl     重新生成 Quartus 工程/约束的脚本
├─ rtl/
│  ├─ alu.v / alucontrol.v / control.v
│  ├─ pc.v / regfile.v / signext.v
│  ├─ datapath.v / cpu_top.v
│  ├─ imem.v / dmem.v           64 字、initial 初始化
│  ├─ board_top.v               板上顶层
│  ├─ key_debounce.v            按键同步 + 10ms 消抖
│  └─ seg7_decoder.v            4bit -> 七段（共阴高有效）
├─ sim/
│  ├─ tb_cpu_hw.v               CPU 初始化 + CE 单步测试
│  └─ tb_board_top.v            顶层按键/显示测试
├─ test/
│  ├─ asm.py                    原仓库极简汇编器
│  ├─ prog1.asm / prog2.asm / t_*.asm
│  └─ 生成的 .hex / .expect
├─ tools/
│  └─ gen_mem.py                汇编 + 生成 imem/dmem
├─ docs/
│  ├─ design.txt                原仓库设计参考
│  └─ original_README.txt       原仓库 README（仅存档）
└─ output_files/
   ├─ step_max10_cpu.sof        可下载到 10M08 的 JTAG 文件
   └─ 编译报告
```

---

## 6. 本工程相对原仓库的改动

1. **加单步/运行控制**
   - `pc.v`、`regfile.v`、`dmem.v` 增加 `ce`（clock enable）
   - `cpu_top` / `datapath` 增加 `ce`
   - `board_top` 根据 KEY1/KEY2 生成 `ce`
   - 不再用“分频时钟”驱动 CPU，CPU 始终在 12MHz 下工作，靠 CE 停/走

2. **存储器**
   - 256 字改为 64 字
   - `initial` 写入 `prog1` 机器码和初值
   - dmem 的写使能受 `ce` 控制
   - 保持组合读，保证单周期取指/读数据不额外占拍

3. **调试接口**
   - `regfile` 增加第三个只读端口，仅用于显示，不影响 CPU
   - `board_top`：LED 显示 PC；两位七段显示所选寄存器；KEY4 复位；按键消抖

4. **时序约束**
   - `step_max10_cpu.sdc` 约束 12MHz 时钟
   - 按键/拨码按异步输入，加 false path

---

## 7. 指令集与限制

当前指令集仍为原仓库的 8 条：

`add / sub / and / or / slt / lw / sw / beq`

**能验证：**

- R 型运算、有符号 `slt`
- `lw/sw` 数据存储器读写
- `beq` 相等/不相等、向前/向后分支
- 循环（`prog2`）
- 寄存器堆、`$zero` 保护、PC 更新
- 单周期：每条指令在一个 CPU 时钟沿完成（CE=1 时）

**没有/限制：**

- 没有 `addi`、`j`、`jal`、`jr`；循环计数需靠 DMEM 里的常数
- 没有停机指令；`.halt` 是 `beq $0,$0,-1` 原地自旋
- 没有 UART/VGA/外部输入设备；只靠板载按键/拨码/数码管/LED 观察
- 程序/数据各 64 字；更大程序需改存储器版本（128 字要重新确认资源）
- 没有流水线/冒险处理（本来就是单周期，不需要）
- 本工程未包含 SignalTap `.stp` 配置；需要抓内部信号时可在 Quartus 中用 USB-Blaster/JTAG 加 SignalTap

---

## 8. 编译与仿真命令

### Quartus

```powershell
# 在工程根目录
quartus_sh --flow compile step_max10_cpu
```

或直接用 Quartus Prime 打开 `step_max10_cpu.qpf`，编译后下载 `output_files/step_max10_cpu.sof`。

如果改了引脚/文件列表，可运行：

```powershell
quartus_sh -t make_quartus_project.tcl
```

### ModelSim（可用 Quartus 自带或独立安装的版本）

```powershell
# CPU 硬件初始化 + CE 单步测试
vlib work
vlog -sv rtl/*.v sim/tb_cpu_hw.v
vsim -c -voptargs="+acc" -do "run -all; quit -f" tb_cpu_hw

# 顶层按键/显示测试
vlog -sv rtl/*.v sim/tb_board_top.v
vsim -c -voptargs="+acc" -do "run -all; quit -f" tb_board_top
```

`tb_board_top.v` 用 `defparam` 把消抖时间改成了 1ms，只影响仿真，不影响综合。

---

## 9. 上板注意事项

1. 数码管按**共阴、高有效段选、低有效位选**处理，按键按**低有效**处理，沿用了之前 `max10-keys-seg` 工程的结论。
   - 如果整位不亮：把 `board_top.v` 里 `dig1/dig2` 改成 `1'b1` 试试。
   - 如果字形不对：检查 `seg1/seg2` 的 a~g 引脚顺序是否与 V1.5 表一致。
   - 如果按键方向反了：改 `key_debounce` 的 `KEY_ACTIVE` 参数。
2. 下载 `.sof` 后按 KEY4 复位，先按 KEY1 单步几次，看 LED 是否按 PC 递增（每次 PC+4）。
3. 按住 KEY2 约 10ms 后连续运行，`prog1` 会在极短时间内跑到 halt；PC 应停在 `0x3C`。
4. 如果要把 bit stream 固化到板载 flash，请使用 Quartus Programmer 生成/下载 `.pof`（本工程已生成 `.pof`）。
