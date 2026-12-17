`default_nettype none // this reports undeclared nets

module single_cycle_cpu(
	input wire logic clk, reset
);
	
	// control unit control signals
	logic reg_file_wen;
	logic[3:0] alu_op;
	logic ctrl_alu_input_mux;
	logic ctrl_dmem_wen;
	logic[1:0] ctrl_reg_data_in_mux;
	logic ctrl_pc_next_mux;
	logic ctrl_jalr_mux;
	logic branching;
	logic branch_on_zero;
	logic ctrl_jalr_signal;
	logic ctrl_auipc_signal;
	
	// instruction fetch
	logic[31:0] pc_current;
	logic[31:0] pc_next;
	logic[31:0] inst;
	logic [31:0] mux_to_adder;
	logic [31:0] jalr_mux_to_adder;
	
	// register file
	logic[4:0] rd, rs, rt;
	logic[6:0] op, funct7;
	logic[2:0] funct3;
	logic[31:0] rs_out, rt_out, imm, mux_to_reg;
	
	//alu
	logic[31:0] a,b, result, mux_to_alu;
	logic zero_flag;
	
	//data mem
	logic[31:0]	dmem_out;
	
	//
	logic [31:0] pc_adder_out, auipc_mux_to_mux4;
	
	// LSU control signals
	logic [1:0] ctrl_access_size;
	logic ctrl_unsigned_load;

	// LSU datapath signals
	logic [31:0] lsu_load_data;
	logic [31:0] lsu_write_data;
	logic [3:0] lsu_byte_wen;
	logic lsu_load_en;
	logic lsu_misaligned;
	
	
	control control1(
		.op(op),
		.funct7(funct7),
		.rd(rd),
		.rs(rs),
		.rt(rt),
		.funct3(funct3),
		.reg_file_wen(reg_file_wen),
		.alu_op(alu_op),
		.mux_to_alu(ctrl_alu_input_mux),
		.dmem_wen(ctrl_dmem_wen),
		.reg_data_in_mux(ctrl_reg_data_in_mux),
		.branching(branching),
		.branch_on_zero(branch_on_zero),
		.jalr_signal(ctrl_jalr_signal),
		.jalr_mux(ctrl_jalr_mux),
		.auipc_signal(ctrl_auipc_signal),
		.access_size(ctrl_access_size),
		.unsigned_load(ctrl_unsigned_load)
	);
	
	assign lsu_load_en = reg_file_wen && (ctrl_reg_data_in_mux == 2'b01);
	
	adder adder1(
		.pc(jalr_mux_to_adder),
		.pc_next(pc_adder_out),
		.b(mux_to_adder)
	);
	
	assign pc_next = ctrl_jalr_mux ? ({pc_adder_out[31:1], 1'b0}) : pc_adder_out;
	
	//jalr
	mux2 mux22 (
		.d0(pc_current),
		.d1(a),
		.s(ctrl_jalr_mux),
		.y(jalr_mux_to_adder)
	);
	
	branch_logic branch_logic1(
		.branching(branching),
		.branch_on_zero(branch_on_zero),
		.zero_flag(zero_flag),
		.pc_next_mux(ctrl_pc_next_mux)
	);
	
	mux2 mux23 (
		.d0(32'd4),
		.d1(imm),
		.s(ctrl_pc_next_mux | ctrl_jalr_signal),
		.y(mux_to_adder)
	);
	
	pc pc1(clk, reset, 1'b1, pc_next, pc_current);
	imem imem1(pc_current, inst);
	
	decoder decoder1(inst, op, funct7, rd, rs, rt, funct3, imm);
	reg_file reg_file1(clk, reg_file_wen && !lsu_misaligned, rd, rs, rt, mux_to_reg, a, b);
	
	//selecting input to data_in of register file
	mux4 mux41(
		.d0(result),
		.d1(lsu_load_data),
		.d2(pc_current + 4),
		.d3(auipc_mux_to_mux4),
		.s(ctrl_reg_data_in_mux),
		.y(mux_to_reg)
	);
	
	// differentiating between auipc (1) and lui (0)
	mux2 mux24 (
		.d0(imm),
		.d1(pc_current + imm),
		.s(ctrl_auipc_signal),
		.y(auipc_mux_to_mux4)
	);
	
	
	//selecting input to alu
	mux2 mux21(
		.d0(b),
		.d1(imm),
		.s(ctrl_alu_input_mux),
		.y(mux_to_alu)
	);
	
	alu alu1(
		.alu_op(alu_op),
		.a(a),
		.b(mux_to_alu),
		.result(result),
		.zero_flag(zero_flag)
	);
	
	dmem dmem1(
		 .clk(clk),
		 .data_in(lsu_write_data),
		 .addr(result),
		 .wen(lsu_byte_wen),
		 .data_out(dmem_out)
	);
		
	lsu lsu1(
		 .addr(result),
		 .rt_data(b),
		 .mem_read_data(dmem_out),

		 .access_size(ctrl_access_size),
		 .unsigned_load(ctrl_unsigned_load),
		 .load_en(lsu_load_en),
		 .store_en(ctrl_dmem_wen),

		 .load_data(lsu_load_data),
		 .mem_write_data(lsu_write_data),
		 .byte_wen(lsu_byte_wen),
		 .misaligned(lsu_misaligned)
	);
	

endmodule
