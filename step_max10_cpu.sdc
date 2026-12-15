create_clock -name clk -period 83.333 [get_ports clk]
derive_clock_uncertainty
# 按键/拨码都先经过同步器或消抖器，按异步输入处理
set_false_path -from [get_ports {key[*] sw[*]}]
