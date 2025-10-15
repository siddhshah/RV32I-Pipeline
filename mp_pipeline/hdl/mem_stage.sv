module mem_stage
import rv32i_types::*;
(
  input ex_mem_t      ex_mem_reg,
  output mem_wb_t     mem_wb_reg_next,
  output logic        dmem_stall,
  input logic         dmem_resp,
  input logic [31:0]  dmem_rdata,
  input logic [31:0]  hold_rdata,
  input logic         hold_valid
);

  logic [31:0] rshift, data;
  logic [31:0] loaded;
  logic [1:0] offset;
  logic mem_active, have_data;
  assign mem_active = ex_mem_reg.mem_re | ex_mem_reg.mem_we;

  always_comb begin
    dmem_stall = ex_mem_reg.valid & mem_active & ~dmem_resp;

    mem_wb_reg_next = '0;
    loaded = 32'b0;

    mem_wb_reg_next.pc = ex_mem_reg.pc;
    mem_wb_reg_next.pc_next = ex_mem_reg.pc_next;
    mem_wb_reg_next.inst = ex_mem_reg.inst;
    mem_wb_reg_next.rd = ex_mem_reg.rd;
    mem_wb_reg_next.rd_we = ex_mem_reg.rd_we;
    mem_wb_reg_next.rs1 = ex_mem_reg.rs1;
    mem_wb_reg_next.rs2 = ex_mem_reg.rs2;
    mem_wb_reg_next.rs1_v = ex_mem_reg.rs1_v;
    mem_wb_reg_next.rs2_v = ex_mem_reg.rs2_v;
    mem_wb_reg_next.src1_eff = ex_mem_reg.src1_eff;
    mem_wb_reg_next.src2_eff = ex_mem_reg.src2_eff;

    mem_wb_reg_next.valid = ex_mem_reg.valid;
    mem_wb_reg_next.wb_value  = ex_mem_reg.ex_result;
    mem_wb_reg_next.mem_rdata = '0;
    
    mem_wb_reg_next.mem_addr  = ex_mem_reg.mem_addr;
    mem_wb_reg_next.mem_rmask = ex_mem_reg.mem_rmask;
    mem_wb_reg_next.mem_wmask = ex_mem_reg.mem_wmask;
    mem_wb_reg_next.mem_wdata = ex_mem_reg.mem_wdata;

    if (ex_mem_reg.mem_re) begin
      have_data = dmem_resp | hold_valid;
      data = hold_valid ? hold_rdata : dmem_rdata;

      if(have_data) begin
        mem_wb_reg_next.mem_rdata = data;
        offset = ex_mem_reg.mem_addr[1:0];
        rshift = data >> (8 * offset);
        loaded = 32'b0;

        unique case (ex_mem_reg.mem_size)
          MS_B: loaded = ex_mem_reg.mem_unsigned ? {24'b0, rshift[7:0]} : {{24{rshift[7]}}, rshift[7:0]};
          MS_H: loaded = ex_mem_reg.mem_unsigned ? {16'b0, rshift[15:0]} : {{16{rshift[15]}}, rshift[15:0]};
          default: loaded = mem_wb_reg_next.mem_rdata; // MS_W
        endcase

        mem_wb_reg_next.wb_value = loaded;
      end else begin
        mem_wb_reg_next.mem_rdata = 32'b0;
      end
    end 

    if (ex_mem_reg.valid && !mem_active) begin
      mem_wb_reg_next.wb_value = ex_mem_reg.ex_result;
    end else if (ex_mem_reg.valid && ex_mem_reg.mem_re) begin
      mem_wb_reg_next.wb_value = loaded;
    end else if (ex_mem_reg.valid && ex_mem_reg.mem_we) begin
      mem_wb_reg_next.wb_value = 32'b0;
    end

  end
endmodule : mem_stage
