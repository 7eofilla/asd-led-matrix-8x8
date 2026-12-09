# Run from repo root: vivado -mode batch -source fpga/build_vivado.tcl
set out_dir "fpga/vivado_out"
file mkdir $out_dir

read_verilog -sv {
    src/font_rom.sv
    src/display_scanner.sv
    src/led_matrix_core.sv
    fpga/tech_clk_gen.sv
    fpga/input_sync.sv
    fpga/led_matrix_fpga_top.sv
}
read_xdc fpga/basys3.xdc

synth_design -top led_matrix_fpga_top -part xc7a35tcpg236-1 \
    -verilog_define TARGET_XILINX=1 -generic BTN_ACTIVE_LOW=0

opt_design
place_design
route_design

report_utilization -file $out_dir/utilization.rpt
report_timing_summary -file $out_dir/timing_summary.rpt
write_bitstream -force $out_dir/led_matrix_basys3.bit

puts "=== Selesai! Cek $out_dir/utilization.rpt & timing_summary.rpt ==="

