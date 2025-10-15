module id_stage
import rv32i_types::*;
(
  //input logic [31:0] inst,
  // input logic [31:0] cpu_pc,
  // input logic [31:0] cpu_pc_next,
  // input logic        imem_resp,
  output logic [4:0] rs1_s,
  output logic [4:0] rs2_s,
  input logic [31:0] rs1_v,
  input logic [31:0] rs2_v,
  input if_id_t      if_id_reg,
  output id_ex_t     id_ex_reg_next
);

  logic [6:0] opcode;
  logic [4:0] rd;
  logic [4:0] rs1, rs2;
  logic [2:0] funct3;
  logic [6:0] funct7;
  logic [31:0] inst;

  assign inst   = if_id_reg.inst;
  assign opcode = inst[6:0];
  assign rd = inst[11:7];
  assign funct3 = inst[14:12];
  assign rs1 = inst[19:15];
  assign rs2 = inst[24:20];
  assign funct7 = inst[31:25];

  logic [31:0] i_imm, s_imm, b_imm, u_imm, j_imm;

  assign i_imm = {{20{inst[31]}}, inst[31:20]};
  assign s_imm = {{20{inst[31]}}, inst[31:25], inst[11:7]};
  assign b_imm = {{19{inst[31]}}, inst[31], inst[7], inst[30:25], inst[11:8], 1'b0};
  assign u_imm = {inst[31:12], 12'b0};
  assign j_imm = {{11{inst[31]}}, inst[31], inst[19:12], inst[20], inst[30:21], 1'b0};

  always_comb begin
    // Check if the current inputs are valid...
    // Add logic to decode instruction

    id_ex_reg_next = '0;

    id_ex_reg_next.valid = if_id_reg.valid;
    id_ex_reg_next.pc = if_id_reg.pc;
    id_ex_reg_next.pc_next = if_id_reg.pc_next;

    rs1_s = rs1;
    rs2_s = rs2;

    id_ex_reg_next.inst = inst;

    id_ex_reg_next.rs1 = rs1;
    id_ex_reg_next.rs2 = rs2;
    id_ex_reg_next.rd = rd;
    id_ex_reg_next.rs1_v = rs1_v;
    id_ex_reg_next.rs2_v = rs2_v;

    id_ex_reg_next.alu_op = alu_add;
    id_ex_reg_next.alu_m1_sel = rs1_out;
    id_ex_reg_next.alu_m2_sel = 1'b0;
    id_ex_reg_next.rd_we = 1'b0;
    id_ex_reg_next.wb_sel = 1'b0;
    id_ex_reg_next.cmp_op = beq;
    id_ex_reg_next.use_cmp = 1'b0;
    id_ex_reg_next.imm = 32'b0;

    id_ex_reg_next.mem_re  = 1'b0;
    id_ex_reg_next.mem_we  = 1'b0;

    unique case (rv32i_opcode'(opcode))

      // U-type
      op_lui: begin
        id_ex_reg_next.rd_we = 1'b1;
        id_ex_reg_next.rd = rd;
        id_ex_reg_next.use_cmp = 1'b0;
        id_ex_reg_next.is_branch = 1'b0;

        id_ex_reg_next.imm = u_imm;
        id_ex_reg_next.alu_op = alu_add;
        id_ex_reg_next.alu_m1_sel = rs1_out;
        id_ex_reg_next.alu_m2_sel = 1'b1;

        id_ex_reg_next.rs1_v = 32'b0;
        id_ex_reg_next.rs1 = 5'd0;
        rs1_s = 5'd0;

        id_ex_reg_next.mem_re  = 1'b0;
        id_ex_reg_next.mem_we  = 1'b0;
      end

      op_auipc: begin
        id_ex_reg_next.rd_we = (rd != 0);
        id_ex_reg_next.imm = u_imm;
        id_ex_reg_next.alu_op = alu_add;
        id_ex_reg_next.alu_m1_sel = pc_out;
        id_ex_reg_next.alu_m2_sel = 1'b1;

        id_ex_reg_next.mem_re  = 1'b0;
        id_ex_reg_next.mem_we  = 1'b0;
      end

      // I-type ALU-imm
      op_imm: begin
        id_ex_reg_next.rd_we = (rd != 0);
        id_ex_reg_next.imm = i_imm;
        id_ex_reg_next.alu_m1_sel = rs1_out;
        id_ex_reg_next.alu_m2_sel = 1'b1;
        rs1_s = rs1;

        id_ex_reg_next.rs2 = 5'd0;
        id_ex_reg_next.rs2_v = 32'b0;

        id_ex_reg_next.mem_re  = 1'b0;
        id_ex_reg_next.mem_we  = 1'b0;

        // set id_ex_reg_next.rs1 and rs1_v to their proper values accordingly
        id_ex_reg_next.rd = rd;
        id_ex_reg_next.use_cmp = 1'b0;
        id_ex_reg_next.rs1 = rs1;
        id_ex_reg_next.rs1_v = rs1_v;

        unique case (arith_funct3_t'(funct3))
          add : id_ex_reg_next.alu_op = alu_add;
          sll : id_ex_reg_next.alu_op = alu_sll;
          axor: id_ex_reg_next.alu_op = alu_xor;
          aor : id_ex_reg_next.alu_op = alu_or;
          aand: id_ex_reg_next.alu_op = alu_and;
          sr  : id_ex_reg_next.alu_op = (inst[30] ? alu_sra : alu_srl);
          slt : begin 
            id_ex_reg_next.use_cmp = 1'b1;
            id_ex_reg_next.cmp_op = blt;  
          end
          sltu: begin
            id_ex_reg_next.use_cmp = 1'b1; 
            id_ex_reg_next.cmp_op = bltu;
          end
        endcase
      end

      // I-type LOAD
      op_load: begin
        id_ex_reg_next.rd_we = (rd != 0);
        id_ex_reg_next.imm   = i_imm;
        id_ex_reg_next.alu_m1_sel = rs1_out;
        id_ex_reg_next.alu_m2_sel = 1'b1;
        id_ex_reg_next.alu_op = alu_add;

        id_ex_reg_next.mem_re  = 1'b1;
        id_ex_reg_next.mem_we  = 1'b0;
        id_ex_reg_next.mem_unsigned = (funct3 == lbu) || (funct3 == lhu);

        rs1_s = rs1;

        unique case (load_funct3_t'(funct3))
          lb, lbu: id_ex_reg_next.mem_size = MS_B;
          lh, lhu: id_ex_reg_next.mem_size = MS_H;
          lw:      id_ex_reg_next.mem_size = MS_W;
          default: id_ex_reg_next.valid = 1'b0;
        endcase
      end

      // S-type STORE
      op_store: begin
        id_ex_reg_next.rd_we = 1'b0; // store doesn’t write back
        id_ex_reg_next.imm   = s_imm;
        id_ex_reg_next.alu_m1_sel = rs1_out;
        id_ex_reg_next.alu_m2_sel = 1'b1;
        id_ex_reg_next.alu_op = alu_add;

        id_ex_reg_next.mem_re  = 1'b0;
        id_ex_reg_next.mem_we  = 1'b1;
        id_ex_reg_next.mem_unsigned = 1'b0;

        rs1_s = rs1;   // base address
        rs2_s = rs2;   // store data comes from rs2

        id_ex_reg_next.rd = '0;

        unique case (store_funct3_t'(funct3))
          sb: id_ex_reg_next.mem_size = MS_B;
          sh: id_ex_reg_next.mem_size = MS_H;
          sw: id_ex_reg_next.mem_size = MS_W;
          default: id_ex_reg_next.valid = 1'b0;
        endcase
      end

      // R-type ALU
      op_reg: begin
        id_ex_reg_next.rd_we = (rd != 0);
        rs1_s = rs1;
        rs2_s = rs2;
        id_ex_reg_next.alu_m1_sel = rs1_out;
        id_ex_reg_next.alu_m2_sel = 1'b0;

        id_ex_reg_next.mem_re  = 1'b0;
        id_ex_reg_next.mem_we  = 1'b0;

        unique case (arith_funct3_t'(funct3))
          add  : id_ex_reg_next.alu_op = (funct7[5] ? alu_sub : alu_add);
          sll  : id_ex_reg_next.alu_op = alu_sll;
          axor : id_ex_reg_next.alu_op = alu_xor;
          aor  : id_ex_reg_next.alu_op = alu_or;
          aand : id_ex_reg_next.alu_op = alu_and;
          sr   : id_ex_reg_next.alu_op = (funct7[5] ? alu_sra : alu_srl);
          slt  : begin
            id_ex_reg_next.use_cmp = 1'b1;
            id_ex_reg_next.cmp_op = blt;   // signed
          end
          sltu : begin
            id_ex_reg_next.use_cmp = 1'b1;
            id_ex_reg_next.cmp_op = bltu;  // unsigned
          end
        endcase
      end

      op_br: begin
        id_ex_reg_next.is_branch = 1'b1;
        id_ex_reg_next.use_cmp   = 1'b1;
        id_ex_reg_next.rd_we     = 1'b0;
        id_ex_reg_next.imm       = b_imm;
        id_ex_reg_next.alu_m1_sel= pc_out;
        id_ex_reg_next.alu_m2_sel= 1'b1;
        id_ex_reg_next.alu_op    = alu_add;

        rs1_s = rs1;
        rs2_s = rs2;

        id_ex_reg_next.rs1 = rs1;
        id_ex_reg_next.rs2 = rs2;
        id_ex_reg_next.rs1_v = rs1_v;
        id_ex_reg_next.rs2_v = rs2_v;

        id_ex_reg_next.rd = 5'd0;

        unique case (branch_funct3_t'(funct3))
          beq : id_ex_reg_next.cmp_op = beq;
          bne : id_ex_reg_next.cmp_op = bne;
          blt : id_ex_reg_next.cmp_op = blt;
          bge : id_ex_reg_next.cmp_op = bge;
          bltu: id_ex_reg_next.cmp_op = bltu;
          bgeu: id_ex_reg_next.cmp_op = bgeu;
          default: id_ex_reg_next.valid = 1'b0;
        endcase
        id_ex_reg_next.imm = b_imm;
      end

      op_jal: begin
        id_ex_reg_next.is_jal    = 1'b1;
        id_ex_reg_next.rd_we     = (rd != 0);
        id_ex_reg_next.imm       = j_imm;
        // rd <- pc+4
        id_ex_reg_next.wb_sel    = 1'b0; // keep using ex_result; set ex_result to pc+4
        id_ex_reg_next.alu_m1_sel= pc_out;
        id_ex_reg_next.alu_m2_sel= 1'b1;
        id_ex_reg_next.alu_op    = alu_add; // for target calc (pc + imm)
      end

      op_jalr: begin
        id_ex_reg_next.is_jalr   = 1'b1;
        id_ex_reg_next.rd_we     = (rd != 0);
        id_ex_reg_next.imm       = i_imm;
        id_ex_reg_next.alu_m1_sel= rs1_out; // base
        id_ex_reg_next.alu_m2_sel= 1'b1;    // +imm
        id_ex_reg_next.alu_op    = alu_add; // for target calc (rs1+imm)
      end

      default: begin
        id_ex_reg_next.valid = 1'b0;
      end
    endcase
  end
endmodule : id_stage
