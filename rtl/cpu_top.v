`timescale 1ns/1ps
//------------------------------------------------------------------
// cpu_top: 顶层 = datapath + control
//   对外只有 clk / rst 两个口，不上板所以不需要别的。
//   tb 例化的是 cpu_top dut (...)，实例名 u_datapath / u_control 别改。
//------------------------------------------------------------------
module cpu_top (
    input  wire clk,
    input  wire rst,
    input  wire ce,
    // 上板调试端口（仿真时可不接）
    input  wire [4:0]  dbg_reg_sel,
    output wire [31:0] dbg_pc,
    output wire [31:0] dbg_instr,
    output wire [31:0] dbg_reg_value,
    output wire [31:0] dbg_alu_result,
    output wire [31:0] dbg_dmem_rdata,
    output wire        dbg_memwrite
);

    // control 和 datapath 之间的控制信号
    wire        regdst;
    wire        alusrc;
    wire        memtoreg;
    wire        regwrite;
    wire        memread;
    wire        memwrite;
    wire        branch;
    wire [1:0]  aluop;
    wire [5:0]  opcode;

    // TODO: 例化两个模块，把上面的线连上
    //
    //   control  u_control  ( .opcode(opcode), .regdst(regdst), ... );
    //   datapath u_datapath ( .clk(clk), .rst(rst), .opcode(opcode),
    //                         .regdst(regdst), ... );
datapath u_datapath (
    .clk(clk),
    .rst(rst),
    .ce(ce),
    .regdst(regdst),
    .alusrc(alusrc),
    .memtoreg(memtoreg),
    .regwrite(regwrite),
    .memread(memread),
    .memwrite(memwrite),
    .branch(branch),
    .aluop(aluop),
    .opcode(opcode),
    .dbg_reg_sel(dbg_reg_sel),
    .dbg_pc(dbg_pc),
    .dbg_instr(dbg_instr),
    .dbg_reg_value(dbg_reg_value),
    .dbg_alu_result(dbg_alu_result),
    .dbg_dmem_rdata(dbg_dmem_rdata),
    .dbg_memwrite(dbg_memwrite)
);

control u_control (
    .opcode(opcode),
    .regdst(regdst),
    .alusrc(alusrc),
    .memtoreg(memtoreg),
    .regwrite(regwrite),
    .memread(memread),
    .memwrite(memwrite),
    .branch(branch),
    .aluop(aluop)
);
endmodule
