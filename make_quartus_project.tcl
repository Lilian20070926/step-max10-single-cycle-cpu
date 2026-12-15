# 用法（在工程根目录）：
#   quartus_sh -t make_quartus_project.tcl
# 目标：STEP-MAX10 V2.0 / 10M08SCM153I7G，顶层 board_top。
project_new step_max10_cpu -revision step_max10_cpu -overwrite

set_global_assignment -name FAMILY "MAX 10"
set_global_assignment -name DEVICE 10M08SCM153I7G
set_global_assignment -name TOP_LEVEL_ENTITY board_top
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
set_global_assignment -name NUM_PARALLEL_PROCESSORS 4

foreach f {alu.v alucontrol.v board_top.v control.v cpu_top.v datapath.v dmem.v imem.v key_debounce.v pc.v regfile.v seg7_decoder.v signext.v} {
    set_global_assignment -name VERILOG_FILE rtl/$f
}

set_global_assignment -name STRATIX_DEVICE_IO_STANDARD "3.3-V LVTTL"
set_global_assignment -name RESERVE_ALL_UNUSED_PINS "AS INPUT TRI-STATED"
set_global_assignment -name SDC_FILE step_max10_cpu.sdc

# 12MHz 板上时钟
set_location_assignment PIN_J5 -to clk
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to clk

# 4 个按键（低有效）：KEY1 单步，KEY2 连续运行，KEY4 复位
set_location_assignment PIN_J9  -to {key[0]}
set_location_assignment PIN_K14 -to {key[1]}
set_location_assignment PIN_J11 -to {key[2]}
set_location_assignment PIN_J14 -to {key[3]}
foreach i {0 1 2 3} {
    set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to "key\[$i\]"
    set_instance_assignment -name WEAK_PULL_UP_RESISTOR ON -to "key\[$i\]"
}

# 4 个拨码开关：选择观察寄存器
set_location_assignment PIN_J12 -to {sw[0]}
set_location_assignment PIN_H11 -to {sw[1]}
set_location_assignment PIN_H12 -to {sw[2]}
set_location_assignment PIN_H13 -to {sw[3]}
foreach i {0 1 2 3} {
    set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to "sw\[$i\]"
}

# 8 个 LED：显示 PC[7:0]
set_location_assignment PIN_N15 -to {led[0]}
set_location_assignment PIN_N14 -to {led[1]}
set_location_assignment PIN_M14 -to {led[2]}
set_location_assignment PIN_M12 -to {led[3]}
set_location_assignment PIN_L15 -to {led[4]}
set_location_assignment PIN_K12 -to {led[5]}
set_location_assignment PIN_L11 -to {led[6]}
set_location_assignment PIN_K11 -to {led[7]}
foreach i {0 1 2 3 4 5 6 7} {
    set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to "led\[$i\]"
}

# 数码管 1：A..G,DP
set_location_assignment PIN_E1 -to {seg1[0]}
set_location_assignment PIN_D2 -to {seg1[1]}
set_location_assignment PIN_K2 -to {seg1[2]}
set_location_assignment PIN_J2 -to {seg1[3]}
set_location_assignment PIN_G2 -to {seg1[4]}
set_location_assignment PIN_F5 -to {seg1[5]}
set_location_assignment PIN_G5 -to {seg1[6]}
set_location_assignment PIN_L1 -to {seg1[7]}
# 数码管 2：A..G,DP
set_location_assignment PIN_A3 -to {seg2[0]}
set_location_assignment PIN_A2 -to {seg2[1]}
set_location_assignment PIN_P2 -to {seg2[2]}
set_location_assignment PIN_P1 -to {seg2[3]}
set_location_assignment PIN_N1 -to {seg2[4]}
set_location_assignment PIN_C1 -to {seg2[5]}
set_location_assignment PIN_C2 -to {seg2[6]}
set_location_assignment PIN_R2 -to {seg2[7]}
foreach s {seg1 seg2} {
    foreach i {0 1 2 3 4 5 6 7} {
        set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to "$s\[$i\]"
    }
}

# 位选：共阴，低有效
set_location_assignment PIN_E2 -to dig1
set_location_assignment PIN_B1 -to dig2
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to dig1
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to dig2

project_close
