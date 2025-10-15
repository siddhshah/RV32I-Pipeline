module if_stage
import rv32i_types::*;
(
  input   logic           rst,
  input   logic   [31:0]  pc, pc_next,

  input   logic           redirect,
  input   logic   [31:0]  ctrl_target,

  input   logic           imem_resp,
  input   logic   [31:0]  imem_rdata,

  output  logic   [31:0]  imem_addr,
  output  logic   [3:0]   imem_mask,
  output  logic           imem_stall,
  output  if_id_t         if_id_reg_next,

  input   logic           global_stall,
  input   logic           load_use_stall
);

  assign imem_mask = 4'b1111;
  assign imem_stall = ~imem_resp;

  always_comb begin

    if (rst) imem_addr = 32'haaaaa000;
    else if (redirect) imem_addr = {ctrl_target[31:2], 2'b00};
    else if (global_stall || load_use_stall) imem_addr = pc;
    else imem_addr = pc_next;

    if_id_reg_next = '0;
    if_id_reg_next.valid = imem_resp & ~redirect;
    if_id_reg_next.pc = {pc[31:2], 2'b00};
    if_id_reg_next.pc_next = {pc_next[31:2], 2'b00};
    if_id_reg_next.inst = imem_rdata;

  end
endmodule : if_stage
