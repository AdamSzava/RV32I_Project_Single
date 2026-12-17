module single_cycle_cpu(
	input clk, reset,
	output logic[31:0] test
);
	
	// control unit control signals
	logic reg_file_wen;
	logic[3:0] alu_op;
	
	// instruction fetch
	logic[31:0] pc_current;
	logic[31:0] pc_next;
	logic[31:0] inst;
	
	// register file
	logic[4:0] rd, rs, rt;
	logic[6:0] op, funct7;
	logic[2:0] funct3;
	
	//alu
	logic[31:0] a,b, result;
	
	control control1(
		.op(op),
		.funct7(funct7),
		.rd(rd),
		.rs(rs),
		.rt(rt),
		.funct3(funct3),
		.reg_file_wen(reg_file_wen),
		.alu_op(alu_op)
	);
	
	adder adder1(pc_current, pc_next);
	pc pc1(clk, reset, 1'b1, pc_next, pc_current);
	imem imem1(pc_current, inst);
	
	
	
	decoder decoder1(inst, op, funct7, rd, rs, rt, funct3);
	reg_file reg_file1(clk, reg_file_wen, rd, rs, rt, result, a, b, test);
	
	alu alu1(
		.alu_op(alu_op),
		.a(a),
		.b(b),
		.result(result)
	);
	

endmodule
