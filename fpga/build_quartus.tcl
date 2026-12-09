# Compile DE1-SoC project (Cyclone V 5CSEMA5F31C6):
#   quartus_sh -t fpga/build_quartus.tcl
set script_dir [file dirname [file normalize [info script]]]
cd $script_dir

load_package flow
project_new -overwrite led_matrix_de1soc
source de1_soc.qsf
execute_flow -compile
project_close
puts "=== Compilation complete: fpga/output_files/led_matrix_de1soc.sof ==="
