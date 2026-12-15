`timescale 1ns/1ps
//------------------------------------------------------------------
// tb_cpu_hw: 验证"上板版" CPU：
//   1) imem/dmem 的 initial 初始化是否生效（prog1）
//   2) ce=0 时 PC 不动；ce 单拍时只走一条指令
//   3) ce=1 连续运行到 .halt 后，寄存器/内存与 prog1.expect 一致
//------------------------------------------------------------------
module tb_cpu_hw;

    reg clk = 0;
    reg rst = 1;
    reg ce  = 0;
    reg [4:0] dbg_reg_sel = 5'd8;
    wire [31:0] dbg_pc, dbg_instr, dbg_reg_value;
    wire [31:0] dbg_alu_result, dbg_dmem_rdata;
    wire dbg_memwrite;

    always #5 clk = ~clk;   // 100MHz 仿真；功能与 12MHz 无关

    cpu_top dut (
        .clk(clk),
        .rst(rst),
        .ce(ce),
        .dbg_reg_sel(dbg_reg_sel),
        .dbg_pc(dbg_pc),
        .dbg_instr(dbg_instr),
        .dbg_reg_value(dbg_reg_value),
        .dbg_alu_result(dbg_alu_result),
        .dbg_dmem_rdata(dbg_dmem_rdata),
        .dbg_memwrite(dbg_memwrite)
    );

    integer errors = 0;
    integer cycles;
    reg halted;
    reg [31:0] pc_prev;

    task check_reg(input [4:0] r, input [31:0] exp);
        begin
            if (dut.u_datapath.u_regfile.regs[r] !== exp) begin
                errors = errors + 1;
                $display("FAIL reg[%0d]: exp=%08h got=%08h",
                         r, exp, dut.u_datapath.u_regfile.regs[r]);
            end
        end
    endtask

    task check_mem(input [7:0] a, input [31:0] exp);
        begin
            if (dut.u_datapath.u_dmem.mem[a] !== exp) begin
                errors = errors + 1;
                $display("FAIL DM[%0d]: exp=%08h got=%08h",
                         a, exp, dut.u_datapath.u_dmem.mem[a]);
            end
        end
    endtask

    initial begin
        // 复位：ce 保持 0
        repeat (2) @(posedge clk);
        @(negedge clk) rst = 0;

        // 1) ce=0 时 PC 必须停在 0
        repeat (3) @(posedge clk);
        #1;
        if (dut.u_datapath.u_pc.pc !== 32'h0000_0000) begin
            errors = errors + 1;
            $display("FAIL: ce=0 时 PC 变了: %08h", dut.u_datapath.u_pc.pc);
        end

        // 2) 单拍 ce=1：只执行第一条 lw $t0,0($zero)
        @(negedge clk) ce = 1;
        @(posedge clk); #1;
        @(negedge clk) ce = 0;
        if (dut.u_datapath.u_pc.pc !== 32'h0000_0004) begin
            errors = errors + 1;
            $display("FAIL: 单步后 PC 应为 4，实际 %08h", dut.u_datapath.u_pc.pc);
        end
        check_reg(5'd8, 32'h0000_0005);   // t0 = DM[0] = 5

        // 再停 3 拍，PC 仍应为 4
        repeat (3) @(posedge clk);
        #1;
        if (dut.u_datapath.u_pc.pc !== 32'h0000_0004) begin
            errors = errors + 1;
            $display("FAIL: ce=0 时 PC 继续走了: %08h", dut.u_datapath.u_pc.pc);
        end

        // 3) ce=1 连续运行到 .halt（PC=0x3c）
        @(negedge clk) ce = 1;
        cycles = 0;
        halted = 0;
        while (cycles < 200 && !halted) begin
            @(posedge clk); #1;
            cycles = cycles + 1;
            if (dut.u_datapath.u_pc.pc === 32'h0000_003c)
                halted = 1;
        end
        // 若没到 0x3c，后面的检查会报错

        // 确认 halt 处 PC 稳定，同时完成终止检查
        pc_prev = dut.u_datapath.u_pc.pc;
        repeat (5) begin
            @(posedge clk); #1;
            if (dut.u_datapath.u_pc.pc !== pc_prev) begin
                errors = errors + 1;
                $display("FAIL: 到 halt 后 PC 还在变: %08h -> %08h",
                         pc_prev, dut.u_datapath.u_pc.pc);
            end
        end

        if (dut.u_datapath.u_pc.pc !== 32'h0000_003c) begin
            errors = errors + 1;
            $display("FAIL: 程序没有停在 PC=0x3c，实际 %08h",
                     dut.u_datapath.u_pc.pc);
        end

        // prog1 的终态
        check_reg(5'd8,  32'h0000_0005);  // t0
        check_reg(5'd9,  32'h0000_0003);  // t1
        check_reg(5'd10, 32'h0000_0001);  // t2
        check_reg(5'd16, 32'h0000_0008);  // s0
        check_reg(5'd17, 32'h0000_0002);  // s1
        check_reg(5'd18, 32'h0000_0001);  // s2
        check_reg(5'd19, 32'h0000_0007);  // s3
        check_reg(5'd20, 32'h0000_0001);  // s4
        check_reg(5'd21, 32'h0000_0000);  // s5
        check_reg(5'd22, 32'h0000_0001);  // s6
        check_reg(5'd23, 32'h0000_0000);  // s7
        check_mem(8'd3,  32'h0000_0008);  // DM[3]

        if (errors == 0)
            $display("*** PASS: 上板版 CPU 的初始化、单步 CE 和 prog1 终态全部正确 ***");
        else
            $display("*** FAIL: %0d 项不符 ***", errors);
        $finish;
    end

endmodule
