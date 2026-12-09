# =============================================================================
# TimeQuest Timing Constraints (.sdc) — DE1-SoC (50 MHz)
# =============================================================================

create_clock -name board_clk -period 20.000 [get_ports {board_clk}]
derive_pll_clocks
derive_clock_uncertainty

set_false_path -from [get_ports {btn_rst sw[*]}]
set_false_path -to   [get_ports {led_row[*] led_col[*] led_locked hex0_n[*] an_n[*]}]
