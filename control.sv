module control(
	input logic[6:0] op, funct7,
	input logic[4:0] rd, rs, rt,
	input logic[2:0] funct3,
	output logic reg_file_wen,
	output logic[3:0] alu_op
);



	// Subroutine to set safe default values for all control signals
    function automatic void set_defaults(
        output logic       reg_file_wen,
        output logic[3:0] alu_op
    );
        reg_file_wen = 1'b0;
        alu_op = 4'b0;
    endfunction

	always_comb begin
		case(op)
			//op
			51	:	begin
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
							default : set_defaults(reg_file_wen, alu_op);
						endcase
					end
					//funct7
					7'b0100000	:	begin
						case(funct3)
							3'b000	:	{reg_file_wen, alu_op} = {1'b1,4'b0001};
							3'b101	:	{reg_file_wen, alu_op} = {1'b1,4'b0111};
							default : set_defaults(reg_file_wen, alu_op);
						endcase
					end
					default: set_defaults(reg_file_wen, alu_op);
				endcase
			end
			default: set_defaults(reg_file_wen, alu_op);
		
		endcase
	end

endmodule