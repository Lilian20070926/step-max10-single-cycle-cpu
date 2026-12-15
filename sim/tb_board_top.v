`timescale 1ns/1ps
//------------------------------------------------------------------
// tb_board_top: 验证上板顶层
//   - 把消抖参数临时改成 1ms，缩短仿真
//   - KEY1 单步一次 -> PC 从 0 到 4
//   - KEY2 按住连续运行 -> prog1 跑到 halt，PC=0x3c
//   - KEY4 复位 -> PC 回 0
//   - 检查 LED 和两位七段显示
//------------------------------------------------------------------
module tb_board_top;

    reg clk = 0;
    reg [3:0] key = 4'b1111;   // 低有效，初始都不按
    reg [3:0] sw  = 4'b0000;   // 选 t0（reg 8）
    wire [7:0] led;
    wire [7:0] seg1, seg2;
    wire dig1, dig2;

    always #41.667 clk = ~clk;  // 12MHz

    board_top dut (
        .clk(clk),
        .key(key),
        .sw(sw),
        .led(led),
        .seg1(seg1),
        .seg2(seg2),
        .dig1(dig1),
        .dig2(dig2)
    );

    defparam dut.u_key_debounce.DEBOUNCE_MS = 1;

    integer errors = 0;
    integer cycles;

    initial begin
        // 上电，等复位和消抖稳定
        #2_000_000;

        if (dut.u_cpu.u_datapath.u_pc.pc !== 32'h0000_0000) begin
            errors = errors + 1;
            $display("FAIL: 上电后 PC 不是 0: %08h",
                     dut.u_cpu.u_datapath.u_pc.pc);
        end

        // KEY1 单步一次
        key[0] = 1'b0;
        #2_000_000;
        key[0] = 1'b1;
        #2_000_000;

        if (dut.u_cpu.u_datapath.u_pc.pc !== 32'h0000_0004) begin
            errors = errors + 1;
            $display("FAIL: KEY1 单步后 PC 应为 4，实际 %08h",
                     dut.u_cpu.u_datapath.u_pc.pc);
        end
        if (dut.dbg_reg_value[7:0] !== 8'h05) begin
            errors = errors + 1;
            $display("FAIL: 单步后 t0 应为 5，实际 %02h", dut.dbg_reg_value[7:0]);
        end

        // KEY2 按住连续运行到 halt
        key[1] = 1'b0;
        #2_000_000;
        key[1] = 1'b1;
        #2_000_000;

        if (dut.u_cpu.u_datapath.u_pc.pc !== 32'h0000_003c) begin
            errors = errors + 1;
            $display("FAIL: 连续运行后 PC 应为 0x3c，实际 %08h",
                     dut.u_cpu.u_datapath.u_pc.pc);
        end
        if (led !== 8'h3c) begin
            errors = errors + 1;
            $display("FAIL: LED 应显示 PC 低 8 位 3c，实际 %02h", led);
        end
        if (dut.dbg_reg_value[7:0] !== 8'h05) begin
            errors = errors + 1;
            $display("FAIL: 终态 t0 显示应为 05，实际 %02h", dut.dbg_reg_value[7:0]);
        end
        if (dig1 !== 1'b0 || dig2 !== 1'b0) begin
            errors = errors + 1;
            $display("FAIL: 两位位选应为 0（共阴常亮）");
        end
        // 选中 t0=5，数码管 1/2 应显示 0/5
        if (seg1 !== 8'h3f || seg2 !== 8'h6d) begin
            errors = errors + 1;
            $display("FAIL: 七段显示应为 0x3f/0x6d，实际 %02h/%02h", seg1, seg2);
        end

        // 切到 s0（SW3=1），应显示 08
        sw = 4'b1000;
        #1_000;
        if (dut.dbg_reg_value[7:0] !== 8'h08) begin
            errors = errors + 1;
            $display("FAIL: 拨码切到 s0 后应显示 08，实际 %02h",
                     dut.dbg_reg_value[7:0]);
        end
        if (seg1 !== 8'h3f || seg2 !== 8'h7f) begin
            errors = errors + 1;
            $display("FAIL: s0=8 时七段应为 0x3f/0x7f，实际 %02h/%02h", seg1, seg2);
        end

        // KEY4 复位
        key[3] = 1'b0;
        #2_000_000;
        if (dut.u_cpu.u_datapath.u_pc.pc !== 32'h0000_0000) begin
            errors = errors + 1;
            $display("FAIL: KEY4 复位后 PC 应回 0，实际 %08h",
                     dut.u_cpu.u_datapath.u_pc.pc);
        end
        key[3] = 1'b1;
        #2_000_000;

        if (errors == 0)
            $display("*** PASS: board_top 的复位、单步、连续运行和显示全部正确 ***");
        else
            $display("*** FAIL: %0d 项不符 ***", errors);
        $finish;
    end

endmodule
