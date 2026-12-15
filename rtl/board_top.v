`timescale 1ns/1ps
//------------------------------------------------------------------
// board_top: 单周期 CPU 上板顶层（STEP-MAX10 V2.0 / 10M08）
//   - clk      : 12MHz PCLK (PIN_J5)
//   - key[3:0] : KEY4=复位；KEY1=单步；按住 KEY2=连续运行（均低有效）
//   - sw[3:0]  : SW3=0 选择 t0~t7，SW3=1 选择 s0~s7；SW2~SW0 选具体寄存器
//   - led[7:0] : 显示 PC 的低 8 位
//   - seg1/2   : 两位七段显示所选寄存器的低 8 位（十六进制）
//   - dig1/2   : 两位位选，均常亮（低有效）
//------------------------------------------------------------------
module board_top (
    input  wire       clk,
    input  wire [3:0] key,
    input  wire [3:0] sw,
    output wire [7:0] led,
    output wire [7:0] seg1,
    output wire [7:0] seg2,
    output wire       dig1,
    output wire       dig2
);

    // 上电复位 + 按键消抖
    reg  [3:0] por_cnt  = 4'd0;
    wire       por_rst_n = por_cnt[3];

    always @(posedge clk) begin
        if (!por_cnt[3])
            por_cnt <= por_cnt + 4'd1;
    end

    wire [3:0] key_val;
    key_debounce u_key_debounce (
        .clk     (clk),
        .rst_n   (por_rst_n),
        .key_in  (key),
        .key_out (key_val)
    );

    // KEY4 复位，释放同步到 12MHz
    reg [1:0] rst_rel = 2'b00;
    always @(posedge clk or posedge key_val[3]) begin
        if (key_val[3])
            rst_rel <= 2'b00;
        else
            rst_rel <= {rst_rel[0], 1'b1};
    end
    wire cpu_rst = ~rst_rel[1];

    // 单步/连续运行：KEY1 按下产生一拍 ce；按住 KEY2 连续运行
    reg  key1_d = 1'b0;
    always @(posedge clk)
        key1_d <= key_val[0];
    wire step_pulse = key_val[0] & ~key1_d;
    wire cpu_ce     = key_val[1] | step_pulse;

    // 拨码开关同步，选择观察寄存器
    reg [3:0] sw0, sw1;
    always @(posedge clk) begin
        sw0 <= sw;
        sw1 <= sw0;
    end
    wire [4:0] dbg_reg_sel =
        sw1[3] ? (5'd16 + {2'b00, sw1[2:0]}) : (5'd8 + {2'b00, sw1[2:0]});

    // CPU 实例
    wire [31:0] dbg_pc, dbg_instr, dbg_reg_value;
    wire [31:0] dbg_alu_result, dbg_dmem_rdata;
    wire        dbg_memwrite;

    cpu_top u_cpu (
        .clk          (clk),
        .rst          (cpu_rst),
        .ce           (cpu_ce),
        .dbg_reg_sel  (dbg_reg_sel),
        .dbg_pc       (dbg_pc),
        .dbg_instr    (dbg_instr),
        .dbg_reg_value(dbg_reg_value),
        .dbg_alu_result(dbg_alu_result),
        .dbg_dmem_rdata(dbg_dmem_rdata),
        .dbg_memwrite (dbg_memwrite)
    );

    assign led = dbg_pc[7:0];

    // 两位十六进制显示：数码管 1 显示高半字节，数码管 2 显示低半字节
    wire [6:0] seg_hi, seg_lo;

    seg7_decoder u_seg_hi (
        .bcd (dbg_reg_value[7:4]),
        .seg (seg_hi)
    );
    seg7_decoder u_seg_lo (
        .bcd (dbg_reg_value[3:0]),
        .seg (seg_lo)
    );

    assign seg1 = {1'b0, seg_hi};   // 最高位 DP 不点亮
    assign seg2 = {1'b0, seg_lo};
    assign dig1 = 1'b0;             // 共阴位选低有效
    assign dig2 = 1'b0;

endmodule
