module control(
	input logic[6:0] op, funct7,
	input logic[4:0] rd, rs, rt,
	input logic[2:0] funct3,
	output logic reg_file_wen, mux_to_alu, dmem_wen, branching, branch_on_zero, jalr_mux, jalr_signal,
	output logic auipc_signal,
	output logic[1:0] reg_data_in_mux,
	output logic[3:0] alu_op,
	output logic [1:0] access_size,
	output logic unsigned_load
);


	always_comb begin
		reg_file_wen = 1'b0;
		alu_op = 4'b0;
		mux_to_alu = 1'b0;
		dmem_wen = 1'b0;
		reg_data_in_mux = 2'b00;
		branching = 1'b0;
		branch_on_zero = 1'b0;
		jalr_mux = 1'b0;
		jalr_signal = 1'b0;
		auipc_signal = 1'b0;
		access_size = 2'b00;
		unsigned_load = 1'b0;
		
		
		case(op)
			//op
			// R - type
			7'd51	:	begin
				case(funct7)
					//funct7
					7'b0	:	begin
						case(funct3)
							3'b000	:	{reg_file_wen, alu_op} = {1'b1,4'b0000};
							3'b001	:	{reg_file_wen, alu_op} = {1'b1,4'b0010};
							3'b010	:	{reg_file_wen, alu_op} = {1'b1,4'b0011};
							3'b011	:	{reg_file_wen, alu_op} = {1'b1,4'b0100};
							3'b100	:	{reg_file_wen, alu_op} = {1'b1,4'b0101};
							3'b101	:	{reg_file_wen, alu_op} = {1'b1,4'b0110};
							3'b110	:	{reg_file_wen, alu_op} = {1'b1,4'b1000};
							3'b111	:	{reg_file_wen, alu_op} = {1'b1,4'b1001};
							default : ;
						endcase
					end
					//funct7
					7'b0100000	:	begin
						case(funct3)
							3'b000	:	{reg_file_wen, alu_op} = {1'b1,4'b0001};
							3'b101	:	{reg_file_wen, alu_op} = {1'b1,4'b0111};
							default : ;
						endcase
					end
					default: ;
				endcase
			end
			// I type 19
			7'd19	:	begin
				case(funct3)
					3'b000	:	{reg_file_wen, alu_op, mux_to_alu} = {1'b1,4'b0000, 1'b1};
					3'b001	:	{reg_file_wen, alu_op, mux_to_alu} = {1'b1,4'b0010, 1'b1};
					3'b010	:	{reg_file_wen, alu_op, mux_to_alu} = {1'b1,4'b0011, 1'b1};
					3'b011	:	{reg_file_wen, alu_op, mux_to_alu} = {1'b1,4'b0100, 1'b1};
					3'b100	:	{reg_file_wen, alu_op, mux_to_alu} = {1'b1,4'b0101, 1'b1};
					3'b101	:	begin
						case(funct7)
							7'b0	:	{reg_file_wen, alu_op, mux_to_alu} = {1'b1,4'b0110, 1'b1};
							7'b0100000	:	{reg_file_wen, alu_op, mux_to_alu} = {1'b1,4'b0111, 1'b1};
							default	:	;
						endcase
					end
					3'b110	:	{reg_file_wen, alu_op, mux_to_alu} = {1'b1,4'b1000, 1'b1};
					3'b111	:	{reg_file_wen, alu_op, mux_to_alu} = {1'b1,4'b1001, 1'b1};
					default	:	;
				endcase
			end
			// I type 3
			7'd3	:	begin
				case(funct3)
					 // LB
					3'b000	:
						 {reg_file_wen, alu_op, mux_to_alu, dmem_wen,
						  reg_data_in_mux, access_size, unsigned_load} =
						 {1'b1, 4'b0000, 1'b1, 1'b0, 2'b01, 2'b10, 1'b0};
					// LH
					3'b001	:
						 {reg_file_wen, alu_op, mux_to_alu, dmem_wen,
						  reg_data_in_mux, access_size, unsigned_load} =
						 {1'b1, 4'b0000, 1'b1, 1'b0, 2'b01, 2'b01, 1'b0};
					// LW
					3'b010	:
						 {reg_file_wen, alu_op, mux_to_alu, dmem_wen,
						  reg_data_in_mux, access_size, unsigned_load} =
						 {1'b1, 4'b0000, 1'b1, 1'b0, 2'b01, 2'b00, 1'b0};
					// LBU
					3'b100	:
						 {reg_file_wen, alu_op, mux_to_alu, dmem_wen,
						  reg_data_in_mux, access_size, unsigned_load} =
						 {1'b1, 4'b0000, 1'b1, 1'b0, 2'b01, 2'b10, 1'b1};
					// LHU
					3'b101	:
						 {reg_file_wen, alu_op, mux_to_alu, dmem_wen,
						  reg_data_in_mux, access_size, unsigned_load} =
						 {1'b1, 4'b0000, 1'b1, 1'b0, 2'b01, 2'b01, 1'b1};
					default	:	;
				endcase
			end
			// I type 103
			7'd103	:	begin
					{reg_data_in_mux, jalr_signal, jalr_mux, reg_file_wen} = {2'b10, 1'b1, 1'b1, 1'b1};
			end
			
			// S type
			7'd35	:	begin
				case(funct3)
					3'b000: // SB
						 {reg_file_wen, alu_op, mux_to_alu, dmem_wen,
						  reg_data_in_mux, access_size, unsigned_load} =
						 {1'b0, 4'b0000, 1'b1, 1'b1, 2'b00, 2'b10, 1'b0};
					3'b001: // SH
						 {reg_file_wen, alu_op, mux_to_alu, dmem_wen,
						  reg_data_in_mux, access_size, unsigned_load} =
						 {1'b0, 4'b0000, 1'b1, 1'b1, 2'b00, 2'b01, 1'b0};
					3'b010: // SW
						 {reg_file_wen, alu_op, mux_to_alu, dmem_wen,
						  reg_data_in_mux, access_size, unsigned_load} =
						 {1'b0, 4'b0000, 1'b1, 1'b1, 2'b00, 2'b00, 1'b0};
					default	:	;
				endcase
			end
			// B type
			7'd99	:	begin
				case(funct3)
					3'b000	:	{branching, branch_on_zero, alu_op} = {1'b1,1'b1, 4'b0001};
					3'b001	:	{branching, branch_on_zero, alu_op} = {1'b1,1'b0, 4'b0001};
					3'b100	:	{branching, branch_on_zero, alu_op} = {1'b1,1'b0, 4'b0011};
					3'b101	:	{branching, branch_on_zero, alu_op} = {1'b1,1'b1, 4'b0011};
					3'b110	:	{branching, branch_on_zero, alu_op} = {1'b1,1'b0, 4'b0100};
					3'b111	:	{branching, branch_on_zero, alu_op} = {1'b1,1'b1, 4'b0100};
					default	:	;
				endcase
			end
			// J type
			7'd111	:	begin
				{reg_data_in_mux, jalr_signal, reg_file_wen} = {2'b10, 1'b1, 1'b1};
			end
			// U type 55
			7'd55	:	begin
				{reg_file_wen, reg_data_in_mux} = {1'b1, 2'b11};
			end
			// U type 23
			7'd23	:	begin
				{reg_file_wen, reg_data_in_mux, auipc_signal} = {1'b1, 2'b11, 1'b1};
			end
			
			default	:	;
		endcase
	end

endmodule