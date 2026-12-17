transcript on
if {[file exists rtl_work]} {
	vdel -lib rtl_work -all
}
vlib rtl_work
vmap work rtl_work

vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/mux2.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/pc.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/alu.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/dmem.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/decoder.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/single_cycle_cpu.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/adder.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/reg_file.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/control.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/branch_logic.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/mux4.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/lsu.sv}
vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/imem.sv}

vlog -sv -work work +incdir+C:/Users/Adam/Quartus/RV32I_Project {C:/Users/Adam/Quartus/RV32I_Project/single_cycle_cpu_tb.sv}

vsim -t 1ps -L altera_ver -L lpm_ver -L sgate_ver -L altera_mf_ver -L altera_lnsim_ver -L fiftyfivenm_ver -L rtl_work -L work -voptargs="+acc"  single_cycle_cpu_tb

add wave *
view structure
view signals
run -all
