onerror {exit -code 1}

vlib work

vlog -work work RV32I_Project.vo

vlog -work work Waveform.vwf.vt

vsim -voptargs=+acc -c -t 1ps -L fiftyfivenm_ver -L altera_ver -L altera_mf_ver -L 220model_ver -L sgate_ver -L altera_lnsim_ver work.single_cycle_cpu_vlg_vec_tst

vcd file -direction RV32I_Project.msim.vcd

vcd add -internal single_cycle_cpu_vlg_vec_tst/*

vcd add -internal single_cycle_cpu_vlg_vec_tst/i1/*

run -all

quit -f

