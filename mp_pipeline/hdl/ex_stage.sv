module ex_stage
import rv32i_types::*;
(
  input   id_ex_t         id_ex_reg,
  output  ex_mem_t        ex_mem_reg_next,

  output  logic   [3:0]   dmem_rmask,
  output  logic   [3:0]   dmem_wmask,
  output  logic   [31:0]  dmem_wdata,

  input   fwd_t           ex_mem_fwd,
  input   fwd_t           mem_wb_fwd,

  output  logic           ctrl_take,
  output  logic   [31:0]  ctrl_target
);

  // ALU / CMP
  logic [31:0] a, b, aluout;
  logic [2:0]  aluop, cmpop;
  logic        cmpout;

  // local helpers
  logic [31:0] addr;
  logic [1:0]  offset;
  logic [3:0]  rmask, wmask;
  logic [31:0] wdata_shift;

  logic take;
  logic [31:0] target;
  logic [31:0] cmp_a, cmp_b;

  cmp cmp_i (.a(cmp_a), .b(cmp_b), .cmpop(cmpop), .cmpout(cmpout));
  alu alu   (.a(a),     .b(b),     .aluop(aluop), .aluout(aluout));

  function automatic logic [31:0] fwd_mux(
    input logic [4:0]  src_idx,
    input logic [31:0] src_val
  );
    logic [31:0] r = src_val;
    if (src_idx != 5'd0) begin
      if (ex_mem_fwd.valid && (ex_mem_fwd.rd == src_idx)) r = ex_mem_fwd.value;
      else if (mem_wb_fwd.valid && (mem_wb_fwd.rd == src_idx)) r = mem_wb_fwd.value;
    end
    return r;
  endfunction

  logic [31:0] rs1_eff, rs2_eff;
  logic [31:0] jalr_sum;

  logic [31:0] ex_result_tmp;
  logic [1:0] hw_off;

  always_comb begin

    hw_off = id_ex_reg.imm[1:0];

    rs1_eff = id_ex_reg.rs1_v;
    rs2_eff = id_ex_reg.rs2_v;

    rs1_eff = fwd_mux(id_ex_reg.rs1, rs1_eff);
    rs2_eff = fwd_mux(id_ex_reg.rs2, rs2_eff);

    a = (id_ex_reg.alu_m1_sel == pc_out) ? id_ex_reg.pc : rs1_eff;
    b = (id_ex_reg.alu_m2_sel) ? id_ex_reg.imm : rs2_eff;
    aluop = id_ex_reg.alu_op;
    cmpop = id_ex_reg.cmp_op;

    ex_mem_reg_next         = '0;
    ex_mem_reg_next.valid   = id_ex_reg.valid;

    ex_mem_reg_next.pc      = id_ex_reg.pc;
    ex_mem_reg_next.pc_next = id_ex_reg.pc_next;
    ex_mem_reg_next.inst    = id_ex_reg.inst;

    ex_mem_reg_next.rs1     = id_ex_reg.rs1;
    ex_mem_reg_next.rs2     = id_ex_reg.rs2;
    ex_mem_reg_next.rs1_v   = id_ex_reg.rs1_v;
    ex_mem_reg_next.rs2_v   = id_ex_reg.rs2_v;

    ex_mem_reg_next.src1_eff = rs1_eff;
    ex_mem_reg_next.src2_eff = rs2_eff;

    ex_mem_reg_next.rd      = id_ex_reg.rd;
    ex_mem_reg_next.rd_we   = id_ex_reg.rd_we;

    addr = aluout;
    offset = addr[1:0];

    rmask = 4'b0000;
    wmask = 4'b0000;
    wdata_shift = 32'b0;

    take   = 1'b0;
    target = 32'b0;

    cmp_a = 32'b0;
    cmp_b = 32'b0;

    if (id_ex_reg.is_branch) begin
      cmp_a = rs1_eff;
      cmp_b = rs2_eff;
    end else if (id_ex_reg.use_cmp) begin
      cmp_a = rs1_eff;
      cmp_b = (id_ex_reg.alu_m2_sel) ? id_ex_reg.imm : rs2_eff;
    end

    if (id_ex_reg.is_branch) begin
      take = (cmpout == 1'b1);
      target = id_ex_reg.pc + id_ex_reg.imm;
    end else if (id_ex_reg.is_jal) begin
      take = 1'b1;
      target = id_ex_reg.pc + id_ex_reg.imm;
    end else if (id_ex_reg.is_jalr) begin
      take = 1'b1;
      jalr_sum = rs1_eff + id_ex_reg.imm;
      target = {jalr_sum[31:1], 1'b0};
    end

    ctrl_take = id_ex_reg.valid && take;
    ctrl_target = target;

    ex_mem_reg_next.pc_next = ctrl_take ? ctrl_target : id_ex_reg.pc_next;

    ex_result_tmp = id_ex_reg.use_cmp ? {31'b0, cmpout} : aluout;
    
    if (id_ex_reg.is_branch) begin
      ex_result_tmp = 32'b0;
    end else if (id_ex_reg.is_jal || id_ex_reg.is_jalr) begin 
      ex_result_tmp = id_ex_reg.pc_next;
    end

    ex_mem_reg_next.ex_result = ex_result_tmp;

    if (id_ex_reg.mem_re || id_ex_reg.mem_we) begin
      unique case (id_ex_reg.mem_size)
        MS_B: begin
          rmask = 4'b0001 << offset;
          wmask = 4'b0001 << offset;
        end
        MS_H: begin
          hw_off = {offset[1], 1'b0};
          rmask = 4'b0011 << hw_off;
          wmask = 4'b0011 << hw_off;
        end
        default: begin // MS_W
          rmask = 4'b1111;
          wmask = 4'b1111;
        end
      endcase
      
      unique case (id_ex_reg.mem_size)
        MS_B: wdata_shift = {24'b0, rs2_eff[7:0]} << (8*offset);
        MS_H: wdata_shift = {16'b0, rs2_eff[15:0]} << (8*hw_off);
        MS_W: wdata_shift = rs2_eff;
        default: wdata_shift = rs2_eff;
      endcase

      ex_mem_reg_next.mem_addr = addr;
      ex_mem_reg_next.mem_re = id_ex_reg.mem_re;
      ex_mem_reg_next.mem_we = id_ex_reg.mem_we;
      ex_mem_reg_next.mem_size = id_ex_reg.mem_size;
      ex_mem_reg_next.mem_unsigned = id_ex_reg.mem_unsigned;

      ex_mem_reg_next.mem_rmask = id_ex_reg.mem_re ? rmask : 4'b0000;
      ex_mem_reg_next.mem_wmask = id_ex_reg.mem_we ? wmask : 4'b0000;
      ex_mem_reg_next.mem_wdata = id_ex_reg.mem_we ? wdata_shift : 32'b0;
    end else begin
      ex_mem_reg_next.mem_addr     = 32'b0;
      ex_mem_reg_next.mem_re       = 1'b0;
      ex_mem_reg_next.mem_we       = 1'b0;
      ex_mem_reg_next.mem_size     = MS_W;
      ex_mem_reg_next.mem_unsigned = 1'b0;
      ex_mem_reg_next.mem_rmask    = 4'b0000;
      ex_mem_reg_next.mem_wmask    = 4'b0000;
      ex_mem_reg_next.mem_wdata    = 32'b0;
    end
  end

  assign dmem_rmask = ex_mem_reg_next.mem_rmask;
  assign dmem_wmask = ex_mem_reg_next.mem_wmask;
  assign dmem_wdata = ex_mem_reg_next.mem_wdata;

endmodule : ex_stage