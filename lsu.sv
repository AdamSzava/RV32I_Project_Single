module lsu(
	/* 
		The purpose of this unit is to stand between the data memory and the datapath, and handle
		the loads and stores, mainly those of size smaller than a word.
	*/
	
    // Data signals coming in from the data path
    input logic [1:0] byte_offset,
    input logic [31:0] rt_data,
    input logic [31:0] mem_read_data,

    // Control signals coming in from the control unit
    // access_size: 00 = word, 01 = halfword, 10 = byte
    input logic [1:0] access_size,
    input logic unsigned_load,
    input logic load_en, store_en,

    // Data signals going out to the data memory
    output logic [31:0] load_data,
    output logic [31:0] mem_write_data,

    // Control signals going out to the data memory
    output logic [3:0] byte_wen,
    output logic misaligned
);

    logic [15:0] shifted_data;
    logic [4:0] shift_amount;


    assign shift_amount = {byte_offset, 3'b000};


    // Shift requested memory data into the lower bits
    assign shifted_data = 16'(mem_read_data >> shift_amount);


    // Shift store data into the appropriate byte lanes
    assign mem_write_data = rt_data << shift_amount;


    // Misalignment detection
    always_comb begin
        misaligned = 1'b0;

        if (load_en || store_en) begin
            case (access_size)
                2'b00: misaligned = (byte_offset != 2'b00);
                2'b01: misaligned = byte_offset[0];
                2'b10: misaligned = 1'b0;
                default: misaligned = 1'b0;
            endcase
        end
    end


    // Load data formatting
    always_comb begin
        load_data = 32'b0;

        if (load_en && !misaligned) begin
            case (access_size)

                // LW
                2'b00:
                    load_data = mem_read_data;

                // LH and LHU
                2'b01:
                    load_data = unsigned_load
                        ? {16'b0, shifted_data[15:0]}
                        : {{16{shifted_data[15]}},
                            shifted_data[15:0]};

                // LB and LBU
                2'b10:
                    load_data = unsigned_load
                        ? {24'b0, shifted_data[7:0]}
                        : {{24{shifted_data[7]}},
                            shifted_data[7:0]};

                default:
                    load_data = 32'b0;
            endcase
        end
    end


    // Generate the byte write enables
    always_comb begin
        byte_wen = 4'b0000;

        if (store_en && !misaligned) begin
            case (access_size)

                // SW
                2'b00: byte_wen = 4'b1111;

                // SH
                2'b01: byte_wen = 4'b0011 << byte_offset;

                // SB
                2'b10: byte_wen = 4'b0001 << byte_offset;

                default: byte_wen = 4'b0000;
            endcase
        end
    end

endmodule
