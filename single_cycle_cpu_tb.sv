`timescale 1ns/1ps
`default_nettype none

// Architectural regression for the single-cycle RV32I core.
//
// This testbench loads instructions into the DUT's instruction memory
// hierarchy. It does NOT force architectural registers or data memory.
// Expected state is computed by a separate instruction-level reference model.
//
// Assumptions: 4 KiB IMEM/DMEM, little-endian, PC reset to 0,
// aligned instruction targets, and the project's documented policy of
// suppressing misaligned data writes/loads without traps.
// Hierarchy matches the published RTL: imem1, dmem1, reg_file1.
//
// Optional Questa arguments:
//    +SEED=12345           decimal seed (zero replaced with a nonzero seed)
//    +TRACE                print every checked instruction
//    +FULL_MEMORY_CHECK    compare all known memory bytes every cycle
//
// This is simulation-based verification, not an exhaustive formal proof.

module single_cycle_cpu_tb;
    localparam int IMEM_WORDS = 1024;
    localparam int DMEM_WORDS = 1024;
    localparam int DMEM_BYTES = 4 * DMEM_WORDS;

    localparam int RANDOM_ALU_CASES = 128;
    localparam int RANDOM_MEMORY_CASES = 64;

    typedef logic [31:0] word_t;
    typedef enum int {
        I_ADD, I_SUB, I_SLL, I_SLT, I_SLTU, I_XOR, I_SRL, I_SRA, I_OR, I_AND,
        I_ADDI, I_SLLI, I_SLTI, I_SLTIU, I_XORI, I_SRLI, I_SRAI, I_ORI, I_ANDI,
        I_LUI, I_AUIPC,
        I_BEQ, I_BNE, I_BLT, I_BGE, I_BLTU, I_BGEU,
        I_JAL, I_JALR,
        I_LB, I_LH, I_LW, I_LBU, I_LHU, I_SB, I_SH, I_SW,
        I_COUNT
    } instruction_t;

    logic clk = 1'b0;
    logic reset = 1'b1;
    always #5 clk = ~clk;

    single_cycle_cpu dut (.clk(clk), .reset(reset));

    // Independent program image and architectural model.
    word_t image [0:IMEM_WORDS-1];
    word_t ref_reg [0:31];
    bit reg_known [0:31];
    logic [7:0] ref_mem [0:DMEM_BYTES-1];
    bit mem_known [0:DMEM_BYTES-1];
    word_t ref_pc;
    word_t terminal_pc;
    int image_length;

    // Verification metrics are accumulated across all test phases.
    int unsigned hits [0:I_COUNT-1];
    int unsigned branch_taken [0:5];
    int unsigned branch_not_taken [0:5];
    int unsigned lane_hits [0:I_COUNT-1][0:3];
    int unsigned misalign_hits [0:I_COUNT-1][0:3];
    int unsigned jalr_odd_targets;
    int unsigned total_steps;
    int unsigned phases;
    int unsigned seed = 32'h57c0ffee;
    word_t prng_state;
    bit trace_enable;
    bit full_memory_check;
    string phase_name;

    // -----------------------------------------------------------------
    // Instruction encoders: used only to construct stimulus programs.
    // These take the ISA fields, not the DUT's custom ALU-control codes.
    // -----------------------------------------------------------------
    function automatic word_t enc_r(
        input int f7, rs2, rs1, f3, rd
    );
        return {f7[6:0], rs2[4:0], rs1[4:0], f3[2:0], rd[4:0], 7'h33};
    endfunction

    function automatic word_t enc_i(
        input int imm, rs1, f3, rd, opcode
    );
        return {imm[11:0], rs1[4:0], f3[2:0], rd[4:0], opcode[6:0]};
    endfunction

    function automatic word_t enc_s(
        input int imm, rs2, rs1, f3
    );
        return {imm[11:5], rs2[4:0], rs1[4:0], f3[2:0], imm[4:0], 7'h23};
    endfunction

    function automatic word_t enc_b(
        input int offset, rs2, rs1, f3
    );
        return {offset[12], offset[10:5], rs2[4:0], rs1[4:0], f3[2:0],
                offset[4:1], offset[11], 7'h63};
    endfunction

    function automatic word_t enc_u(
        input word_t value, input int rd, opcode
    );
        return {value[31:12], rd[4:0], opcode[6:0]};
    endfunction

    function automatic word_t enc_j(input int offset, rd);
        return {offset[20], offset[10:1], offset[11], offset[19:12],
                rd[4:0], 7'h6f};
    endfunction

    function automatic word_t sign_extend(input word_t value, input int width);
        word_t result;
        result = value;
        if (value[width-1])
            result = value | (32'hffffffff << width);
        return result;
    endfunction

    // Deliberately constructs arithmetic shift using unsigned shift plus
    // sign fill, rather than duplicating the DUT's signed-shift expression.
    function automatic word_t arithmetic_right(
        input word_t value, input int amount
    );
        word_t result;
        if (amount == 0)
            return value;
        result = value >> amount;
        if (value[31])
            result = result | (32'hffffffff << (32 - amount));
        return result;
    endfunction

    // Repeatable PRNG, independent of simulator-specific $urandom state.
    function automatic word_t random_word();
        prng_state = prng_state ^ (prng_state << 13);
        prng_state = prng_state ^ (prng_state >> 17);
        prng_state = prng_state ^ (prng_state << 5);
        return prng_state;
    endfunction

    // -----------------------------------------------------------------
    // Program builder
    // -----------------------------------------------------------------
    task automatic clear_program();
        image_length = 0;
        for (int i = 0; i < IMEM_WORDS; i++)
            image[i] = 32'h00000013; // NOP
    endtask

    task automatic emit(input word_t instruction_word);
        if (image_length >= IMEM_WORDS)
            $fatal(1, "Test program exceeds configured instruction memory");
        image[image_length] = instruction_word;
        image_length++;
    endtask

    // Load any 32-bit constant using LUI + ADDI. Adding 0x800 accounts
    // for the sign extension of the low 12-bit ADDI immediate.
    task automatic load_constant(input int rd, input word_t value);
        word_t rounded;
        rounded = value + 32'h00000800;
        emit(enc_u(rounded, rd, 7'h37));
        emit(enc_i(int'(value[11:0]), rd, 0, rd, 7'h13));
    endtask

    task automatic boot_program();
        clear_program();
        emit(32'h00000013); // safe instruction at PC=0 during reset
        for (int i = 1; i < 32; i++)
            emit(enc_i(0, 0, 0, i, 7'h13));
    endtask

    task automatic finish_program();
        terminal_pc = word_t'(image_length * 4);
        emit(enc_j(0, 0)); // architectural halt convention: self-loop
    endtask

    // -----------------------------------------------------------------
    // Directed testing. Each program executes normally on the DUT.
    // -----------------------------------------------------------------
    task automatic build_directed();
        int target;
        boot_program();

        // Arithmetic, wraparound, signed/unsigned extremes, shift masking.
        load_constant(1, 32'h80000000);
        load_constant(2, 32'hffffffff);
        load_constant(3, 32'h00000001);
        load_constant(4, 32'h0000001f);
        load_constant(5, 32'h00000020);
        load_constant(6, 32'h0000003f);
        load_constant(7, 32'h7fffffff);
        load_constant(8, 32'h55aa00ff);
        load_constant(9, 32'haa55ff00);

        emit(enc_r(0, 3, 2, 0, 10));        // ADD: wrap to zero
        emit(enc_r(0, 3, 7, 0, 10));        // ADD: signed boundary
        emit(enc_r(32, 3, 1, 0, 10));       // SUB: wrap to 0x7fffffff
        emit(enc_r(32, 8, 8, 0, 10));       // SUB: zero
        emit(enc_r(0, 4, 3, 1, 10));        // SLL: 31
        emit(enc_r(0, 5, 8, 1, 10));        // SLL: 32 -> 0
        emit(enc_r(0, 6, 3, 1, 10));        // SLL: 63 -> 31
        emit(enc_r(0, 7, 1, 2, 10));        // SLT: signed min < max
        emit(enc_r(0, 1, 7, 2, 10));        // SLT: false
        emit(enc_r(0, 1, 7, 3, 10));        // SLTU: true
        emit(enc_r(0, 7, 1, 3, 10));        // SLTU: false
        emit(enc_r(0, 9, 8, 4, 10));        // XOR
        emit(enc_r(0, 4, 1, 5, 10));        // SRL
        emit(enc_r(0, 5, 1, 5, 10));        // SRL: 32 -> 0
        emit(enc_r(32, 4, 1, 5, 10));       // SRA: sign fill
        emit(enc_r(32, 6, 1, 5, 10));       // SRA: 63 -> 31
        emit(enc_r(0, 9, 8, 6, 10));        // OR
        emit(enc_r(0, 9, 8, 7, 10));        // AND

        // Immediate operations, including negative I-type immediates.
        emit(enc_i(-2048, 3, 0, 11, 7'h13)); // ADDI
        emit(enc_i(2047, 3, 0, 11, 7'h13));
        emit(enc_i(31, 3, 1, 11, 7'h13));    // SLLI
        emit(enc_i(-1, 1, 2, 11, 7'h13));    // SLTI
        emit(enc_i(-1, 1, 3, 11, 7'h13));    // SLTIU, distinguishes sign/zero extension
        emit(enc_i(-1, 2, 3, 11, 7'h13));    // SLTIU equality: false
        emit(enc_i(-1, 8, 4, 11, 7'h13));    // XORI
        emit(enc_i(31, 1, 5, 11, 7'h13));    // SRLI
        emit(enc_i(12'h41f, 1, 5, 11, 7'h13));// SRAI
        emit(enc_i(-2048, 8, 6, 11, 7'h13)); // ORI
        emit(enc_i(-1, 8, 7, 11, 7'h13));    // ANDI
        emit(enc_u(32'habcde000, 12, 7'h37)); // LUI
        emit(enc_u(32'hfffff000, 13, 7'h17)); // AUIPC, negative offset
        emit(enc_u(32'h01000000, 13, 7'h17)); // AUIPC, positive offset

        // x0 must remain architecturally zero regardless of writeback.
        emit(enc_i(123, 0, 0, 0, 7'h13));
        emit(enc_r(0, 2, 1, 0, 0));
        emit(enc_i(0, 0, 0, 14, 7'h13));
        emit(enc_r(0, 0, 0, 0, 14));

        // Every branch condition, both taken and not taken.
        // A taken branch skips the following ADDI; the scoreboard
        // checks both the new PC and the skipped register side effect.
        load_constant(1, 32'hffffffff);
        load_constant(2, 32'h00000001);
        load_constant(3, 32'hffffffff);
        emit(enc_b(8, 3, 1, 0)); // BEQ taken
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 2, 1, 0)); // BEQ not taken
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 2, 1, 1)); // BNE taken
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 3, 1, 1)); // BNE not taken
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 2, 1, 4)); // BLT taken: -1 < 1
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 1, 2, 4)); // BLT not taken
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 1, 2, 5)); // BGE taken
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 2, 1, 5)); // BGE not taken
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 3, 1, 5)); // BGE equality: taken
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 1, 2, 6)); // BLTU taken: 1 < 0xffffffff
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 2, 1, 6)); // BLTU not taken
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 2, 1, 7)); // BGEU taken
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 1, 2, 7)); // BGEU not taken
        emit(enc_i(1, 15, 0, 15, 7'h13));
        emit(enc_b(8, 3, 1, 7)); // BGEU equality: taken
        emit(enc_i(1, 15, 0, 15, 7'h13));

        // Backward branch: execute a three-iteration loop.
        emit(enc_i(3, 0, 0, 16, 7'h13));
        emit(enc_i(-1, 16, 0, 16, 7'h13));
        emit(enc_b(-4, 0, 16, 1));

        // JAL must link PC+4, including both positive/negative offsets.
        emit(enc_j(12, 17));             // jump to fourth instruction
        emit(enc_i(1, 18, 0, 18, 7'h13));// backward target
        emit(enc_j(8, 0));               // exit after backward jump
        emit(enc_j(-8, 19));             // jump back to second instruction

        // JALR with odd raw target and rd == rs1. The old rs1 value is
        // used to calculate the target; the destination gets PC+4.
        // load_constant emits exactly two instructions.
        target = (image_length + 4) * 4;
        load_constant(20, word_t'(target + 5));
        emit(enc_i(-4, 20, 0, 20, 7'h67)); // raw target = target + 1
        emit(enc_i(1, 18, 0, 18, 7'h13));  // skipped

        // Real subroutine: JAL link, return via JALR x0,0(x1).
        emit(enc_j(8, 1));
        emit(enc_j(12, 0));
        emit(enc_i(1, 18, 0, 18, 7'h13));
        emit(enc_i(0, 1, 0, 0, 7'h67));

        // Memory test fixture: one word at 0x100, one at 0x104.
        // 0x80ff7f01 has positive and negative signed bytes/halfwords.
        load_constant(21, 32'h00000100);
        load_constant(22, 32'h80ff7f01);
        emit(enc_s(0, 22, 21, 2));          // SW
        emit(enc_s(4, 0, 21, 2));           // adjacent word
        emit(enc_i(0, 21, 2, 23, 7'h03));  // LW
        for (int off = 0; off < 4; off++) begin
            emit(enc_i(off, 21, 0, 23, 7'h03)); // LB, every byte
            emit(enc_i(off, 21, 4, 24, 7'h03)); // LBU
        end
        for (int off = 0; off < 4; off += 2) begin
            emit(enc_i(off, 21, 1, 23, 7'h03)); // LH
            emit(enc_i(off, 21, 5, 24, 7'h03)); // LHU
        end

        // Each partial store must preserve all unselected byte lanes.
        load_constant(22, 32'h1234abcd);
        for (int off = 0; off < 4; off++) begin
            emit(enc_s(off, 22, 21, 0));         // SB
            emit(enc_i(0, 21, 2, 23, 7'h03));   // check entire word
        end
        for (int off = 0; off < 4; off += 2) begin
            emit(enc_s(off, 22, 21, 1));         // SH
            emit(enc_i(0, 21, 2, 23, 7'h03));
        end

        // Project-specific behavior: misaligned accesses suppress
        // architectural writes instead of raising exceptions.
        for (int off = 1; off < 4; off += 2) begin
            emit(enc_i(off, 21, 1, 23, 7'h03)); // misaligned LH
            emit(enc_i(off, 21, 5, 24, 7'h03)); // misaligned LHU
            emit(enc_s(off, 22, 21, 1));        // misaligned SH
        end
        for (int off = 1; off < 4; off++) begin
            emit(enc_i(off, 21, 2, 23, 7'h03)); // misaligned LW
            emit(enc_s(off, 22, 21, 2));        // misaligned SW
        end
        emit(enc_i(0, 21, 2, 23, 7'h03));
        emit(enc_i(4, 21, 2, 24, 7'h03));

        // Upper memory boundary, negative offset, and load to x0.
        load_constant(25, 32'h00001000);
        emit(enc_s(-4, 22, 25, 2));
        emit(enc_i(-4, 25, 2, 26, 7'h03));
        emit(enc_i(-4, 25, 2, 0, 7'h03));
        emit(enc_i(0, 0, 0, 27, 7'h13));
        finish_program();
    endtask

    // -----------------------------------------------------------------
    // Randomized stimulus, using actual instruction words.
    // One case loads two random operands, then selects a legal ALU op.
    // Destination aliases include rs1, rs2, independent rd, and x0.
    // -----------------------------------------------------------------
    task automatic build_random_alu();
        word_t ra, rb, select_word;
        int op, rd, imm;
        boot_program();
        for (int i = 0; i < RANDOM_ALU_CASES; i++) begin
            ra = random_word();
            rb = random_word();
            select_word = random_word();
            // Deliberately inject arithmetic/shift corner values.
            case (i % 8)
                0: ra = 32'h80000000;
                1: ra = 32'hffffffff;
                2: rb = 32'h00000000;
                3: rb = 32'h0000001f;
                4: rb = 32'h00000020;
                5: rb = 32'h0000003f;
                6: ra = 32'h7fffffff;
                default: ;
            endcase
            op = int'(select_word % 19);
            rd = int'(select_word[9:8]);
            imm = int'(rb[11:0]);
            load_constant(1, ra);
            load_constant(2, rb);
            case (op)
                 0: emit(enc_r(0,  2, 1, 0, rd));
                 1: emit(enc_r(32, 2, 1, 0, rd));
                 2: emit(enc_r(0,  2, 1, 1, rd));
                 3: emit(enc_r(0,  2, 1, 2, rd));
                 4: emit(enc_r(0,  2, 1, 3, rd));
                 5: emit(enc_r(0,  2, 1, 4, rd));
                 6: emit(enc_r(0,  2, 1, 5, rd));
                 7: emit(enc_r(32, 2, 1, 5, rd));
                 8: emit(enc_r(0,  2, 1, 6, rd));
                 9: emit(enc_r(0,  2, 1, 7, rd));
                10: emit(enc_i(imm,             1, 0, rd, 7'h13));
                11: emit(enc_i(imm & 31,        1, 1, rd, 7'h13));
                12: emit(enc_i(imm,             1, 2, rd, 7'h13));
                13: emit(enc_i(imm,             1, 3, rd, 7'h13));
                14: emit(enc_i(imm,             1, 4, rd, 7'h13));
                15: emit(enc_i(imm & 31,        1, 5, rd, 7'h13));
                16: emit(enc_i(1024 | (imm&31), 1, 5, rd, 7'h13));
                17: emit(enc_i(imm,             1, 6, rd, 7'h13));
                18: emit(enc_i(imm,             1, 7, rd, 7'h13));
                default: $fatal(1, "Internal ALU generator error");
            endcase
        end
        finish_program();
    endtask

    task automatic build_random_memory();
        word_t choice, base;
        int store_f3, load_f3, store_offset, load_offset;
        boot_program();

        for (int i = 0; i < RANDOM_MEMORY_CASES; i++) begin
            choice = random_word();
            base = 32'h400 + ((random_word() & 32'hff) << 2);
            emit(enc_i(int'(base), 0, 0, 20, 7'h13));
            load_constant(21, random_word());
            emit(enc_s(0, 21, 20, 2)); // initialize the entire word
            load_constant(22, random_word());

            store_f3 = int'(choice % 3);
            case (store_f3)
                0: store_offset = int'(choice[5:4]);
                1: store_offset = 2 * int'(choice[4]);
                default: store_offset = 0;
            endcase
            emit(enc_s(store_offset, 22, 20, store_f3));

            case (int'(choice[10:8]) % 5)
                0: load_f3 = 0; // LB
                1: load_f3 = 1; // LH
                2: load_f3 = 2; // LW
                3: load_f3 = 4; // LBU
                default: load_f3 = 5; // LHU
            endcase
            case (load_f3)
                0, 4: load_offset = int'(choice[13:12]);
                1, 5: load_offset = 2 * int'(choice[12]);
                default: load_offset = 0;
            endcase
            emit(enc_i(load_offset, 20, load_f3, 23, 7'h03));
            emit(enc_i(0, 20, 2, 24, 7'h03)); // verify preserved bytes
        end
        finish_program();
    endtask

    // Exact 41-word program published in riscvtest.txt (prime_sieve.S).
    // Embedded so the regression does not depend on a working directory.
    task automatic build_prime_sieve();
        clear_program();
        emit(32'h10000113); // 0x000
        emit(32'h00100193); // 0x004
        emit(32'h00000213); // 0x008
        emit(32'h00020023); // 0x00c
        emit(32'h00120213); // 0x010
        emit(32'hfe226ce3); // 0x014
        emit(32'h00300023); // 0x018
        emit(32'h003000a3); // 0x01c
        emit(32'h00200293); // 0x020
        emit(32'h01000313); // 0x024
        emit(32'h0002c383); // 0x028
        emit(32'h00039463); // 0x02c
        emit(32'h060000ef); // 0x030
        emit(32'h00128293); // 0x034
        emit(32'hfe62e8e3); // 0x038
        emit(32'h00200293); // 0x03c
        emit(32'h10000413); // 0x040
        emit(32'h00000513); // 0x044
        emit(32'h0002c383); // 0x048
        emit(32'h00039863); // 0x04c
        emit(32'h00541023); // 0x050
        emit(32'h00240413); // 0x054
        emit(32'h00150513); // 0x058
        emit(32'h00128293); // 0x05c
        emit(32'hfe22e4e3); // 0x060
        emit(32'h10000493); // 0x064
        emit(32'h00000593); // 0x068
        emit(32'h00000613); // 0x06c
        emit(32'h0004d603); // 0x070
        emit(32'h00c585b3); // 0x074
        emit(32'h00248493); // 0x078
        emit(32'hfe84eae3); // 0x07c
        emit(32'h20a02023); // 0x080
        emit(32'h20b02223); // 0x084
        emit(32'h20c02423); // 0x088
        emit(32'h0000006f); // 0x08c
        emit(32'h00129693); // 0x090
        emit(32'h00368023); // 0x094
        emit(32'h005686b3); // 0x098
        emit(32'hfe26ece3); // 0x09c
        emit(32'h00008067); // 0x0a0
        terminal_pc = 32'h0000008c;
    endtask

    // -----------------------------------------------------------------
    // Reference model: architectural semantics, independent of ALU
    // control encodings and internal mux selections.
    // -----------------------------------------------------------------
    typedef struct packed {
        instruction_t kind;
        word_t next_pc;
        logic write_reg;
        logic [4:0] rd;
        word_t reg_value;
        logic memory_access;
        logic store;
        logic misaligned;
        word_t address;
        logic [3:0] byte_enable;
        word_t store_word;
        logic branch;
        logic taken;
        logic odd_jalr_target;
    } expected_step_t;

    task automatic reset_reference();
        ref_pc = 32'b0;
        for (int r = 0; r < 32; r++) begin
            ref_reg[r] = 'x;
            reg_known[r] = 1'b0;
        end
        ref_reg[0] = 32'b0;
        reg_known[0] = 1'b1;
        for (int i = 0; i < DMEM_BYTES; i++) begin
            ref_mem[i] = 'x;
            mem_known[i] = 1'b0;
        end
    endtask

    // Decode the expected instruction from the independent program
    // image, and calculate the next architectural state. A write to x0
    // is ignored by the architectural model (physical mem[0] irrelevant).
    task automatic reference_execute(
        input word_t inst,
        output expected_step_t exp
    );
        logic [6:0] opcode, f7;
        logic [2:0] f3;
        logic [4:0] rs1, rs2;
        word_t a, b, imm_i, imm_s, imm_b, imm_u, imm_j;
        word_t loaded, raw_target;
        int unsigned size_bytes, offset, byte_address;

        exp = '0;
        exp.kind = I_COUNT; // guard against missing decode cases
        exp.next_pc = ref_pc + 32'd4;
        exp.rd = inst[11:7];

        opcode = inst[6:0];
        f3 = inst[14:12];
        f7 = inst[31:25];
        rs1 = inst[19:15];
        rs2 = inst[24:20];
        a = ref_reg[rs1];
        b = ref_reg[rs2];

        imm_i = sign_extend({20'b0, inst[31:20]}, 12);
        imm_s = sign_extend({20'b0, inst[31:25], inst[11:7]}, 12);
        imm_b = sign_extend({19'b0, inst[31], inst[7],
                             inst[30:25], inst[11:8], 1'b0}, 13);
        imm_u = {inst[31:12], 12'b0};
        imm_j = sign_extend({11'b0, inst[31], inst[19:12],
                             inst[20], inst[30:21], 1'b0}, 21);

        case (opcode)
            7'h33: begin // OP
                exp.write_reg = 1'b1;
                case ({f7, f3})
                    10'h000: begin exp.kind=I_ADD;  exp.reg_value=a+b; end
                    10'h100: begin exp.kind=I_SUB;  exp.reg_value=a-b; end
                    10'h001: begin exp.kind=I_SLL;  exp.reg_value=a<<b[4:0]; end
                    10'h002: begin exp.kind=I_SLT;  exp.reg_value={31'b0,($signed(a)<$signed(b))}; end
                    10'h003: begin exp.kind=I_SLTU; exp.reg_value={31'b0,(a<b)}; end
                    10'h004: begin exp.kind=I_XOR;  exp.reg_value=a^b; end
                    10'h005: begin exp.kind=I_SRL;  exp.reg_value=a>>b[4:0]; end
                    10'h105: begin exp.kind=I_SRA;  exp.reg_value=arithmetic_right(a,int'(b[4:0])); end
                    10'h006: begin exp.kind=I_OR;   exp.reg_value=a|b; end
                    10'h007: begin exp.kind=I_AND;  exp.reg_value=a&b; end
                    default: $fatal(1, "Unsupported OP encoding %08h", inst);
                endcase
            end

            7'h13: begin // OP-IMM
                exp.write_reg = 1'b1;
                case (f3)
                    3'd0: begin exp.kind=I_ADDI;  exp.reg_value=a+imm_i; end
                    3'd1: begin
                        if (f7 != 7'b0) $fatal(1, "Illegal SLLI encoding");
                        exp.kind=I_SLLI;
                        exp.reg_value=a<<inst[24:20];
                    end
                    3'd2: begin exp.kind=I_SLTI;  exp.reg_value={31'b0,($signed(a)<$signed(imm_i))}; end
                    3'd3: begin exp.kind=I_SLTIU; exp.reg_value={31'b0,(a<imm_i)}; end
                    3'd4: begin exp.kind=I_XORI;  exp.reg_value=a^imm_i; end
                    3'd5: begin
                        case (f7)
                            7'b0000000: begin exp.kind=I_SRLI; exp.reg_value=a>>inst[24:20]; end
                            7'b0100000: begin exp.kind=I_SRAI; exp.reg_value=arithmetic_right(a,int'(inst[24:20])); end
                            default: $fatal(1, "Illegal right-shift immediate encoding");
                        endcase
                    end
                    3'd6: begin exp.kind=I_ORI;  exp.reg_value=a|imm_i; end
                    3'd7: begin exp.kind=I_ANDI; exp.reg_value=a&imm_i; end
                    default: $fatal(1, "Unsupported OP-IMM encoding");
                endcase
            end

            7'h37: begin // LUI
                exp.kind = I_LUI;
                exp.write_reg = 1'b1;
                exp.reg_value = imm_u;
            end
            7'h17: begin // AUIPC
                exp.kind = I_AUIPC;
                exp.write_reg = 1'b1;
                exp.reg_value = ref_pc + imm_u;
            end

            7'h63: begin // Branches: direct comparisons, not ALU flags
                exp.branch = 1'b1;
                case (f3)
                    3'd0: begin exp.kind=I_BEQ;  exp.taken=(a==b); end
                    3'd1: begin exp.kind=I_BNE;  exp.taken=(a!=b); end
                    3'd4: begin exp.kind=I_BLT;  exp.taken=($signed(a)<$signed(b)); end
                    3'd5: begin exp.kind=I_BGE;  exp.taken=($signed(a)>=$signed(b)); end
                    3'd6: begin exp.kind=I_BLTU; exp.taken=(a<b); end
                    3'd7: begin exp.kind=I_BGEU; exp.taken=(a>=b); end
                    default: $fatal(1, "Unsupported branch encoding");
                endcase
                if ($isunknown(exp.taken))
                    $fatal(1, "Reference branch reads unknown operands");
                if (exp.taken)
                    exp.next_pc = ref_pc + imm_b;
            end

            7'h6f: begin // JAL
                exp.kind = I_JAL;
                exp.write_reg = 1'b1;
                exp.reg_value = ref_pc + 32'd4;
                exp.next_pc = ref_pc + imm_j;
            end
            7'h67: begin // JALR
                if (f3 != 3'b0) $fatal(1, "Illegal JALR encoding");
                exp.kind = I_JALR;
                exp.write_reg = 1'b1;
                exp.reg_value = ref_pc + 32'd4;
                raw_target = a + imm_i;
                exp.odd_jalr_target = raw_target[0];
                exp.next_pc = raw_target & 32'hfffffffe;
            end

            7'h03, 7'h23: begin // Loads and stores
                exp.memory_access = 1'b1;
                exp.store = (opcode == 7'h23);
                exp.address = a + (exp.store ? imm_s : imm_i);
                if ($isunknown(exp.address))
                    $fatal(1, "Reference memory address is unknown");

                if (exp.store) begin
                    case (f3)
                        3'd0: begin exp.kind=I_SB; size_bytes=1; end
                        3'd1: begin exp.kind=I_SH; size_bytes=2; end
                        3'd2: begin exp.kind=I_SW; size_bytes=4; end
                        default: $fatal(1, "Unsupported store encoding");
                    endcase
                end else begin
                    case (f3)
                        3'd0: begin exp.kind=I_LB;  size_bytes=1; end
                        3'd1: begin exp.kind=I_LH;  size_bytes=2; end
                        3'd2: begin exp.kind=I_LW;  size_bytes=4; end
                        3'd4: begin exp.kind=I_LBU; size_bytes=1; end
                        3'd5: begin exp.kind=I_LHU; size_bytes=2; end
                        default: $fatal(1, "Unsupported load encoding");
                    endcase
                end

                byte_address = int'(exp.address);
                offset = int'(exp.address[1:0]);

                // This is the DUT's explicitly chosen alignment policy,
                // not a claim that RV32I generally treats misalignment
                // as a no-op. No out-of-range accesses are generated.
                exp.misaligned = ((byte_address % size_bytes) != 0);
                if (byte_address > DMEM_BYTES - size_bytes)
                    $fatal(1, "Test generated out-of-range data access");

                if (!exp.misaligned) begin
                    if (exp.store) begin
                        // Build the expected byte-lane mask and contents
                        // by writing individual bytes, not shifting words.
                        for (int k = 0; k < size_bytes; k++) begin
                            if ($isunknown(b[8*k +: 8]))
                                $fatal(1, "Reference store source is unknown");
                            exp.byte_enable[offset+k] = 1'b1;
                            exp.store_word[8*(offset+k) +: 8] = b[8*k +: 8];
                        end
                    end else begin
                        // Reference data memory is byte-addressed, unlike
                        // the DUT's word array. Read each byte independently.
                        loaded = 32'b0;
                        for (int k = 0; k < size_bytes; k++) begin
                            if (!mem_known[byte_address+k])
                                $fatal(1, "Test loads uninitialized byte at %08h", byte_address+k);
                            loaded[8*k +: 8] = ref_mem[byte_address+k];
                        end
                        if (exp.kind == I_LB)
                            loaded = sign_extend(loaded, 8);
                        else if (exp.kind == I_LH)
                            loaded = sign_extend(loaded, 16);
                        exp.write_reg = 1'b1;
                        exp.reg_value = loaded;
                    end
                end
            end

            default: $fatal(1, "Unsupported instruction %08h at PC=%08h", inst, ref_pc);
        endcase

        if (exp.kind == I_COUNT)
            $fatal(1, "Reference failed to classify instruction %08h", inst);
        if ($isunknown(exp.next_pc) || exp.next_pc[1:0] != 2'b00 ||
            exp.next_pc >= 4*IMEM_WORDS)
            $fatal(1, "Reference next PC is invalid: %08h", exp.next_pc);
        if (exp.write_reg && exp.rd != 0 && $isunknown(exp.reg_value))
            $fatal(1, "Test reads uninitialized reference register: PC=%08h", ref_pc);
    endtask

    // -----------------------------------------------------------------
    // Scoreboard and sampling.
    // Compare the expected transaction before the active edge, then
    // compare architectural state after the nonblocking assignments.
    // -----------------------------------------------------------------
    task automatic compare_memory_word(input int word_index);
        word_t actual;
        actual = dut.dmem1.mem[word_index];
        for (int lane = 0; lane < 4; lane++) begin
            if (mem_known[4*word_index+lane] &&
                actual[8*lane +: 8] !== ref_mem[4*word_index+lane])
                $fatal(1,
                    "[%s] DATA mismatch address=%08h actual=%02h expected=%02h step=%0d",
                    phase_name, 4*word_index+lane, actual[8*lane +: 8],
                    ref_mem[4*word_index+lane], total_steps);
        end
    endtask

    task automatic compare_all_memory();
        for (int i = 0; i < DMEM_WORDS; i++)
            compare_memory_word(i);
    endtask

    task automatic compare_registers(input word_t retired_pc, input word_t inst);
        // mem[0] itself is deliberately NOT compared: your RTL guarantees
        // x0 via its read ports, even if the backing array entry was written.
        for (int r = 1; r < 32; r++)
            if (reg_known[r] && dut.reg_file1.mem[r] !== ref_reg[r])
                $fatal(1,
                    "[%s] REG mismatch after PC=%08h inst=%08h x%0d actual=%08h expected=%08h",
                    phase_name, retired_pc, inst, r, dut.reg_file1.mem[r], ref_reg[r]);
    endtask

    task automatic record_coverage(input expected_step_t exp);
        int branch_index, lane;
        hits[int'(exp.kind)]++;
        if (exp.branch) begin
            branch_index = int'(exp.kind) - int'(I_BEQ);
            if (exp.taken) branch_taken[branch_index]++;
            else branch_not_taken[branch_index]++;
        end
        if (exp.memory_access) begin
            lane = int'(exp.address[1:0]);
            if (exp.misaligned) misalign_hits[int'(exp.kind)][lane]++;
            else lane_hits[int'(exp.kind)][lane]++;
        end
        if (exp.odd_jalr_target) jalr_odd_targets++;
    endtask

    task automatic step_and_check();
        word_t inst, old_pc;
        expected_step_t exp;
        bit expected_rf_write, actual_rf_write;
        int word_index;
        instruction_t checked_kind;

        old_pc = ref_pc;
        if (old_pc[1:0] != 2'b00 || old_pc >= 4*image_length)
            $fatal(1, "[%s] Expected execution outside program: %08h", phase_name, old_pc);
        inst = image[old_pc >> 2];

        // Confirm true instruction fetch independently of the DUT's decoder.
        if (dut.pc_current !== old_pc || dut.inst !== inst)
            $fatal(1,
                "[%s] FETCH mismatch PC actual=%08h expected=%08h instruction actual=%08h expected=%08h",
                phase_name, dut.pc_current, old_pc, dut.inst, inst);

        reference_execute(inst, exp);

        // Architectural x0 property, checked on the actual read ports.
        if ((dut.reg_file1.rs === 5'd0) && (dut.reg_file1.a !== 32'b0))
            $fatal(1, "[%s] x0 nonzero on rs port at PC=%08h", phase_name, old_pc);
        if ((dut.reg_file1.rt === 5'd0) && (dut.reg_file1.b !== 32'b0))
            $fatal(1, "[%s] x0 nonzero on rt port at PC=%08h", phase_name, old_pc);

        // Independently check what will commit at the next rising edge.
        // Ignore physical x0 writes, because architecturally they do nothing.
        expected_rf_write = exp.write_reg && (exp.rd != 5'd0);
        if ($isunknown(dut.reg_file1.we))
            $fatal(1, "[%s] Unknown register write enable at PC=%08h", phase_name, old_pc);
        if (dut.reg_file1.we && $isunknown(dut.reg_file1.rd))
            $fatal(1, "[%s] Unknown writeback register at PC=%08h", phase_name, old_pc);
        actual_rf_write = dut.reg_file1.we && (dut.reg_file1.rd != 5'd0);
        if (actual_rf_write != expected_rf_write)
            $fatal(1,
                "[%s] RF write-enable mismatch PC=%08h inst=%08h actual=%b expected=%b",
                phase_name, old_pc, inst, actual_rf_write, expected_rf_write);
        if (expected_rf_write &&
            (dut.reg_file1.rd !== exp.rd || dut.reg_file1.data_in !== exp.reg_value))
            $fatal(1,
                "[%s] WRITEBACK mismatch PC=%08h inst=%08h rd actual=%0d expected=%0d data actual=%08h expected=%08h",
                phase_name, old_pc, inst, dut.reg_file1.rd, exp.rd,
                dut.reg_file1.data_in, exp.reg_value);

        // Check that every instruction generates the correct store
        // transaction (zero enables on all instructions except aligned stores).
        if (dut.dmem1.wen !== exp.byte_enable)
            $fatal(1,
                "[%s] Byte-enable mismatch PC=%08h inst=%08h actual=%b expected=%b",
                phase_name, old_pc, inst, dut.dmem1.wen, exp.byte_enable);
        if (exp.memory_access) begin
            if (dut.dmem1.addr !== exp.address)
                $fatal(1, "[%s] Address mismatch PC=%08h actual=%08h expected=%08h",
                    phase_name, old_pc, dut.dmem1.addr, exp.address);
            if (dut.lsu_misaligned !== exp.misaligned)
                $fatal(1, "[%s] Misalignment mismatch PC=%08h address=%08h",
                    phase_name, old_pc, exp.address);
        end
        for (int lane = 0; lane < 4; lane++)
            if (exp.byte_enable[lane] &&
                dut.dmem1.data_in[8*lane +: 8] !== exp.store_word[8*lane +: 8])
                $fatal(1, "[%s] Store data mismatch PC=%08h lane=%0d", phase_name, old_pc, lane);

        // The next-PC combinational result is also observed before commit.
        if (dut.pc_next !== exp.next_pc)
            $fatal(1, "[%s] NEXT PC mismatch PC=%08h inst=%08h actual=%08h expected=%08h",
                phase_name, old_pc, inst, dut.pc_next, exp.next_pc);

        @(posedge clk);
        #1; // after nonblocking register/memory updates and combinational settle

        ref_pc = exp.next_pc;
        if (expected_rf_write) begin
            ref_reg[exp.rd] = exp.reg_value;
            reg_known[exp.rd] = 1'b1;
        end
        if (exp.byte_enable != 4'b0000) begin
            word_index = int'(exp.address >> 2);
            for (int lane = 0; lane < 4; lane++)
                if (exp.byte_enable[lane]) begin
                    ref_mem[4*word_index+lane] = exp.store_word[8*lane +: 8];
                    mem_known[4*word_index+lane] = 1'b1;
                end
            // Check the complete affected word, including unchanged lanes.
            compare_memory_word(word_index);
        end

        if (dut.pc_current !== ref_pc)
            $fatal(1, "[%s] PC commit mismatch after %08h: actual=%08h expected=%08h",
                phase_name, old_pc, dut.pc_current, ref_pc);
        compare_registers(old_pc, inst);
        if (full_memory_check) compare_all_memory();

        record_coverage(exp);
        total_steps++;
        if (trace_enable) begin
            checked_kind = exp.kind;
            $display("[%s] step=%0d PC=%08h inst=%08h %-8s next=%08h",
                phase_name, total_steps, old_pc, inst, checked_kind.name(), ref_pc);
        end
    endtask

    // Reset the PC while the previous image is still present, then load
    // the new program at a falling edge. No competing DUT initialization
    // is active at this time: its initial $readmemh ran at time zero.
    // Avoid demanding that the legacy RTL clear RF/DMEM or gate reset writes.
    task automatic reset_and_load();
        @(negedge clk);
        reset = 1'b1;
        repeat (2) @(posedge clk);
        #1;
        if (dut.pc_current !== 32'b0)
            $fatal(1, "[%s] PC did not reset to zero", phase_name);
        @(negedge clk);
        for (int i = 0; i < IMEM_WORDS; i++)
            dut.imem1.mem[i] = image[i];
        reset_reference();
        reset = 1'b0;
        #1; // settle first fetch before checking and committing
    endtask

    task automatic run_phase(
        input string name,
        input int max_steps,
        input int expected_steps
    );
        int steps;
        phase_name = name;
        steps = 0;
        $display("\n--- %s (%0d image words) ---", phase_name, image_length);
        reset_and_load();

        // The trusted reference model controls termination, never
        // the DUT alone. A bad DUT jump fails the PC check immediately.
        while (ref_pc != terminal_pc) begin
            if (steps >= max_steps)
                $fatal(1, "[%s] Timeout: terminal PC=%08h not reached", phase_name, terminal_pc);
            step_and_check();
            steps++;
        end
        if (expected_steps >= 0 && steps != expected_steps)
            $fatal(1, "[%s] Retired %0d instructions; expected %0d",
                phase_name, steps, expected_steps);

        // Confirm final self-loop is stable and has no committed effects.
        repeat (2) step_and_check();
        if (ref_pc !== terminal_pc)
            $fatal(1, "[%s] Terminal self-loop is not stable", phase_name);
        compare_all_memory();
        phases++;
        $display("PASS: %s (%0d instructions before terminal loop)", phase_name, steps);
    endtask

    // -----------------------------------------------------------------
    // End-to-end mathematical check of the sieve.
    // Independent of the instruction-level scoreboard, validate all 256
    // flags, all 54 halfwords and the final result words.
    // -----------------------------------------------------------------
    function automatic logic [7:0] actual_byte(input int address);
        word_t value;
        value = dut.dmem1.mem[address / 4];
        return value[8*(address%4) +: 8];
    endfunction

    function automatic bit is_prime(input int n);
        if (n < 2) return 1'b0;
        for (int divisor = 2; divisor*divisor <= n; divisor++)
            if (n % divisor == 0) return 1'b0;
        return 1'b1;
    endfunction

    task automatic check_sieve_results();
        int count, sum, largest;
        logic [15:0] prime_halfword;
        bit prime;
        count = 0;
        sum = 0;
        largest = 0;
        for (int n = 0; n < 256; n++) begin
            prime = is_prime(n);
            if (actual_byte(n) !== (prime ? 8'd0 : 8'd1))
                $fatal(1, "Sieve composite flag mismatch: n=%0d", n);
            if (prime) begin
                prime_halfword = {actual_byte(257+2*count), actual_byte(256+2*count)};
                if (prime_halfword !== n[15:0])
                    $fatal(1, "Sieve list mismatch at index=%0d actual=%0d expected=%0d",
                        count, prime_halfword, n);
                count++;
                sum += n;
                largest = n;
            end
        end
        if (count != 54 || sum != 6081 || largest != 251)
            $fatal(1, "Internal prime reference error");
        if (dut.reg_file1.mem[10] !== 32'd54 ||
            dut.reg_file1.mem[11] !== 32'd6081 ||
            dut.reg_file1.mem[12] !== 32'd251)
            $fatal(1, "Sieve register signature mismatch: x10=%08h x11=%08h x12=%08h",
                dut.reg_file1.mem[10], dut.reg_file1.mem[11], dut.reg_file1.mem[12]);
        if (dut.dmem1.mem[128] !== 32'd54 ||
            dut.dmem1.mem[129] !== 32'd6081 ||
            dut.dmem1.mem[130] !== 32'd251)
            $fatal(1, "Sieve memory signature mismatch");
        $display("PASS: all sieve flags, prime halfwords, register and memory signatures");
    endtask

    // -----------------------------------------------------------------
    // Mandatory functional coverage goals (portable explicit counters).
    // A regression cannot pass unless all goals have actually executed.
    // -----------------------------------------------------------------
    task automatic require_lane(input instruction_t kind, input int lane);
        if (lane_hits[int'(kind)][lane] == 0)
            $fatal(1, "Missing aligned byte-offset coverage: %s lane=%0d", kind.name(), lane);
    endtask

    task automatic require_misaligned(input instruction_t kind, input int lane);
        if (misalign_hits[int'(kind)][lane] == 0)
            $fatal(1, "Missing misalignment coverage: %s lane=%0d", kind.name(), lane);
    endtask

    task automatic report_coverage();
        instruction_t kind;
        int covered;
        covered = 0;
        $display("\n--- Instruction coverage (executed and checked) ---");
        for (int i = 0; i < I_COUNT; i++) begin
            kind = instruction_t'(i);
            $display("%-9s %0d", kind.name(), hits[i]);
            if (hits[i] == 0)
                $fatal(1, "No executed coverage for %s", kind.name());
            covered++;
        end

        $display("\n--- Branch outcomes ---");
        for (int i = 0; i < 6; i++) begin
            kind = instruction_t'(int'(I_BEQ)+i);
            $display("%-9s taken=%0d not-taken=%0d",
                kind.name(), branch_taken[i], branch_not_taken[i]);
            if (branch_taken[i] == 0 || branch_not_taken[i] == 0)
                $fatal(1, "Missing branch outcome for %s", kind.name());
        end
        for (int lane = 0; lane < 4; lane++) begin
            require_lane(I_LB, lane);
            require_lane(I_LBU, lane);
            require_lane(I_SB, lane);
        end
        for (int lane = 0; lane < 4; lane += 2) begin
            require_lane(I_LH, lane);
            require_lane(I_LHU, lane);
            require_lane(I_SH, lane);
        end
        require_lane(I_LW, 0);
        require_lane(I_SW, 0);
        for (int lane = 1; lane < 4; lane += 2) begin
            require_misaligned(I_LH, lane);
            require_misaligned(I_LHU, lane);
            require_misaligned(I_SH, lane);
        end
        for (int lane = 1; lane < 4; lane++) begin
            require_misaligned(I_LW, lane);
            require_misaligned(I_SW, lane);
        end
        if (jalr_odd_targets == 0)
            $fatal(1, "Missing JALR odd raw-target scenario");

        $display("\nInstruction coverage: %0d/%0d", covered, int'(I_COUNT));
        $display("Branch coverage: 12/12 outcomes");
        $display("Aligned memory-offset coverage: 20/20 combinations");
        $display("Misaligned memory-offset coverage: 12/12 combinations");
        $display("JALR odd-target masking: %0d verified cases", jalr_odd_targets);
    endtask

    initial begin : regression
        trace_enable = $test$plusargs("TRACE");
        full_memory_check = $test$plusargs("FULL_MEMORY_CHECK");
        if ($value$plusargs("SEED=%d", seed)) begin
            if (seed == 0) seed = 1;
        end
        prng_state = seed;
        total_steps = 0;
        phases = 0;
        jalr_odd_targets = 0;
        for (int i = 0; i < I_COUNT; i++) begin
            hits[i] = 0;
            for (int lane = 0; lane < 4; lane++) begin
                lane_hits[i][lane] = 0;
                misalign_hits[i][lane] = 0;
            end
        end
        for (int i = 0; i < 6; i++) begin
            branch_taken[i] = 0;
            branch_not_taken[i] = 0;
        end
        $display("RV32I architectural regression, seed=%0d (0x%08h)", seed, seed);

        build_directed();
        run_phase("Directed ISA and edge cases", 1000, -1);

        build_random_alu();
        run_phase("Randomized arithmetic and dependencies", 1500, -1);

        build_random_memory();
        run_phase("Randomized aligned load/store transactions", 1500, -1);

        build_prime_sieve();
        run_phase("Sieve of Eratosthenes", 4000, 3257);
        check_sieve_results();

        report_coverage();
        $display("\n==================================================");
        $display("PASS: %0d phases; %0d checked instructions; seed=%0d",
            phases, total_steps, seed);
        $display("==================================================");
        $finish;
    end

    // Independent simulation watchdog, beyond all expected test lengths.
    initial begin
        #1000000;
        $fatal(1, "Global regression watchdog expired");
    end
endmodule

`default_nettype wire
