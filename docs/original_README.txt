================================================================
 单周期 CPU 工程骨架  (MIPS 8 条指令)
================================================================

指令集: add sub and or slt lw sw beq
目标:   熟悉 CPU 前端流程，不上板

这份骨架里 RTL 只有端口和 TODO，逻辑留给你自己写；
测试台、汇编器、Makefile 是完整可用的，省掉重复劳动。


----------------------------------------------------------------
 目录
----------------------------------------------------------------
README.txt        本文件，先看这个
docs/design.txt   设计参考：编码表 / 模块清单 / 控制信号表 /
                  关键连线 / 常见坑  <-- 写代码时开着它

Makefile
.gitignore

rtl/              RTL 骨架，10 个模块，只有端口
  pc.v            32 位 PC
  imem.v          指令存储器
  regfile.v       寄存器堆
  signext.v       符号扩展（这个已经写好了，当风格参考）
  alu.v           算术逻辑单元
  alucontrol.v    第二级译码
  control.v       主译码器
  dmem.v          数据存储器
  datapath.v      数据通路
  cpu_top.v       顶层

tb/
  tb_cpu.v        顶层测试台（已写好，带自检和 PASS/FAIL）
  tb_alu.v        单个模块的 mini testbench 范例

test/
  asm.py          极简汇编器（已测过，可直接用）
  prog1.asm       8 条指令全覆盖测试
  prog2.asm       beq 循环 + 负数偏移测试


----------------------------------------------------------------
 环境（Ubuntu）
----------------------------------------------------------------
sudo apt update
sudo apt install -y iverilog gtkwave verilator make python3

iverilog 是 4 态仿真器，能看到 x；verilator 是 2 态但检查更严。
两个都装，分工用，不要只留一个。


----------------------------------------------------------------
 工作顺序（建议）
----------------------------------------------------------------
第 0 步  把整个目录 copy 进虚拟机，cd 进去，确认 make 能跑：
            make help

第 1 步  读 docs/design.txt，把三张表过一遍。有想不通的地方
         先改表，别急着写代码。

第 2 步  自底向上写，每写完一个模块立刻单独验一次，别攒着：
            iverilog -g2012 -Wall -o /tmp/t_alu rtl/alu.v tb/tb_alu.v
            vvp /tmp/t_alu
         建议顺序：
            signext -> alu -> alucontrol -> regfile -> control
            -> imem/dmem -> pc -> datapath -> cpu_top
         除了 alu，其余模块的 mini testbench 照 tb_alu.v 的样子写。

第 3 步  顶层写完，跑 prog1：
            make sim
         看到 *** PASS *** 就说明 8 条指令全对。

第 4 步  换 prog2 再跑一遍，验证循环和负数偏移：
            make sim PROG=prog2

第 5 步  看波形，确认自己真的看懂了数据流：
            make wave


----------------------------------------------------------------
 Makefile 命令
----------------------------------------------------------------
make tb              三个模块级单元测试一起跑
make sim             汇编 + 仿真 + 自检（默认 PROG=prog1）
make sim PROG=t_rtype 只测 R 型五条
make sim PROG=t_mem   只测 lw / sw
make sim PROG=t_beq   只测 beq
make sim PROG=prog2   完整测试 + beq 循环
make asm             只汇编，不仿真
make wave            跑完直接开 gtkwave
make lint            verilator 静态检查
make clean           清理 build 和生成的 hex

注意：所有命令都要在工程根目录执行，因为 $readmemh 的路径是
      相对当前工作目录的，不是相对 .v 文件。


----------------------------------------------------------------
 测试策略：lint 和 TB 查的不是一回事
----------------------------------------------------------------
lint（verilator）只查"写得规不规范"：
    位宽不匹配、输出没赋值、case 漏 default 推出锁存器、敏感表漏信号。
    它查不出"控制信号表填错"这种逻辑错误。
    注意：骨架阶段 lint 会通过，但 CPU 什么都不做 —— 因为占位代码
    把输出都驱动了。别把绿灯当功能正确。

单元测试（make tb）只覆盖三个模块：
    alu、control + alucontrol、regfile
    理由：这三处是"有判断逻辑"的地方，bug 密度最高。
    signext / imem / dmem / pc 太简单，集成时一眼就看出来，
    不值得单独写 TB。

集成测试（make sim PROG=xxx）才是主力，粒度从细到粗：
    t_rtype   只有 R 型五条 + 必要的 lw     -> 挂在这就是 ALU / funct 译码
    t_mem     只有 lw / sw 往返             -> 挂在这就是 dmem 连线
    t_beq     只有 beq 的 taken / not-taken -> 挂在这就是 PC + 分支加法
    prog1     8 条指令全覆盖
    prog2     循环 + 负数偏移

定位顺序：t_rtype 过了再 t_mem，再 t_beq，最后 prog1。
哪一级开始 FAIL，bug 就在那一级，不用去翻别的模块。


----------------------------------------------------------------
 这几个名字不能改（tb 靠层次引用读内部信号）
----------------------------------------------------------------
cpu_top  里：    u_datapath / u_control
datapath 里：    u_pc / u_imem / u_regfile / u_dmem / u_alu
regfile  里：    regs [0:31]
imem/dmem 里：   mem  [0:255]

改了 tb_cpu.v 会报找不到层次。信号名（pc_plus4 / alu_result 之类）
随你，只有实例名和上面几个数组名有约束。


----------------------------------------------------------------
 几句提醒
----------------------------------------------------------------
* 先只跑通 add 一条指令，端到端通了再一条一条加。别一次写完
  8 条再调，那样出错时你没法定位是哪一层的问题。

* 波形里信号是 x，十有八九是某根线压根没赋值，不是"逻辑算错了"。
  先查连接，再查运算。

* 汇编器已经帮你把机器码和期望值都算好了。改了 .asm 之后
  make sim 会自动重新汇编，不用手动跑 python。

* 期望终态写在 .asm 末尾的 .expect 行里，改测试程序时顺手改。
  没写的项就不检查，所以可以先只写关心的那几个。

* .expect 只写"程序真的写过"的寄存器。寄存器上电是 x，不是 0 ——
  一条被 beq 跳过的 add 不会把目标寄存器变成 0，它保持 x。
  想验证"这条被跳过了"，得先预置一个值再看它没变（prog1 里的 $s7
  就是这么做的），别指望它是 0。
