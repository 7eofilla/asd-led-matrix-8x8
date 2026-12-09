# Run from repo root: quartus_sh -t fpga/build_quartus.tcl
load_package flow
project_new -overwrite led_matrix_de1soc
source fpga/de1_soc.qsf
execute_flow -compile
project_close
puts "=== Selesai! Cek output_files/led_matrix_de1soc.fit.summary & .sta.rpt ==="

