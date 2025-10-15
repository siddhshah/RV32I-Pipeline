module cpu
import rv32i_types::*;
(
    input logic         clk,
    input logic         rst,

    output logic [31:0] imem_addr,
    output logic [3:0]  imem_rmask,
    input logic [31:0]  imem_rdata,
    input logic         imem_resp,

    output logic [31:0] dmem_addr,
    output logic [3:0]  dmem_rmask,
    output logic [3:0]  dmem_wmask,
    input logic [31:0]  dmem_rdata,
    output logic [31:0] dmem_wdata,
    input logic         dmem_resp
);

  // Stall Signals
  logic           global_stall;
  logic           imem_stall;
  // logic           dmem_stall;

  logic           commit;

  // PC
  logic [31:0]    pc, pc_next;

  // Regfile Signals
  logic [4:0]     rs1_s, rs2_s, wb_rd_s;
  logic           wb_regf_we;
  logic [31:0]    rs1_v, rs2_v, wb_rd_v;

  // Stage registers
  if_id_t  if_id_reg,  if_id_reg_next;
  id_ex_t  id_ex_reg,  id_ex_reg_next;
  ex_mem_t ex_mem_reg, ex_mem_reg_next;
  mem_wb_t mem_wb_reg, mem_wb_reg_next;

  fwd_t ex_fwd, mem_fwd;

  always_comb begin
    // ex/mem --> ex forwarding
    ex_fwd.valid = ex_mem_reg.valid && ex_mem_reg.rd_we && (ex_mem_reg.rd != 5'd0);
    ex_fwd.rd    = ex_mem_reg.rd;
    ex_fwd.value = ex_mem_reg.ex_result;

    // mem/wb --> ex forwarding
    mem_fwd.valid = mem_wb_reg.valid && mem_wb_reg.rd_we && (mem_wb_reg.rd != 5'd0);
    mem_fwd.rd    = mem_wb_reg.rd;
    mem_fwd.value = mem_wb_reg.wb_value;
  end

  logic mem_enable;
  assign mem_enable = ex_mem_reg.mem_we | ex_mem_reg.mem_re;

  logic hold_valid;
  logic [31:0] hold_rdata;
  logic dmem_waiting;

  logic ctrl_take;
  logic [31:0] ctrl_target;
  wire redirect = ctrl_take;

  logic load_use_stall;
  // assign load_use_stall = (ex_mem_reg.inst[6:0] == op_load) && ex_mem_reg.valid &&
  //                        ((ex_mem_reg.rd != 5'd0 && id_ex_reg.rs1 == ex_mem_reg.rd) ||
  //                         (ex_mem_reg.rd != 5'd0 && id_ex_reg.rs2 == ex_mem_reg.rd));

  assign load_use_stall = (id_ex_reg.valid == 1'b1) &&
    (id_ex_reg.inst[6:0] == op_load) &&
    (if_id_reg.valid == 1'b1) &&
    (id_ex_reg.rd != 5'd0) &&
    ( ((if_id_reg.inst[19:15] == id_ex_reg.rd)) ||
      ((if_id_reg.inst[24:20] == id_ex_reg.rd)) );

  wire [31:0] pc_seq = pc + 32'd4;
  assign pc_next = redirect ? ctrl_target : pc_seq;

  logic pending_mem;
  assign pending_mem = dmem_waiting | (ex_mem_reg.valid && mem_enable && !dmem_resp);
  assign global_stall = imem_stall | pending_mem;

  // assign global_stall = imem_stall | (ex_mem_reg.valid && mem_enable && !(dmem_resp || dmem_waiting));
  assign commit = (!global_stall) ? mem_wb_reg_next.valid : 1'b0;

  always_ff @(posedge clk) begin
    if (rst) begin
      pc <= 32'haaaaa000;
      if_id_reg <= '0;
      id_ex_reg <= '0;
      ex_mem_reg <= '0;
      mem_wb_reg <= '0;
    end else if (!global_stall) begin
      if (redirect) begin
        pc <= ctrl_target;
        if_id_reg <= '0;
        id_ex_reg <= '0;
        ex_mem_reg <= ex_mem_reg_next;
        mem_wb_reg <= mem_wb_reg_next;
      end else if (load_use_stall) begin
        pc <= pc;
        if_id_reg <= if_id_reg;
        id_ex_reg <= '0;
        ex_mem_reg <= ex_mem_reg_next;
        mem_wb_reg <= mem_wb_reg_next;
      end else begin
        pc <= pc_next;
        if_id_reg <= if_id_reg_next;
        id_ex_reg <= id_ex_reg_next;
        ex_mem_reg <= ex_mem_reg_next;
        mem_wb_reg <= mem_wb_reg_next;
      end
    end else if (global_stall) begin
      pc <= pc;
      if_id_reg <= if_id_reg;
      id_ex_reg <= id_ex_reg;
      ex_mem_reg <= ex_mem_reg;
      mem_wb_reg <= mem_wb_reg;
    end
  end

  regfile regfile_i (
    .clk     (clk),
    .rst     (rst),

    .regf_we (wb_regf_we),
    .rd_s    (wb_rd_s),
    .rd_v    (wb_rd_v),

    .rs1_s   (rs1_s),
    .rs2_s   (rs2_s),
    .rs1_v   (rs1_v),
    .rs2_v   (rs2_v)
  );

  if_stage if_stage_i (
    .rst            (rst),
    .imem_addr      (imem_addr),
    .imem_mask      (imem_rmask),
    .imem_stall     (imem_stall),
    .global_stall   (global_stall),
    .load_use_stall (load_use_stall),
    .imem_resp      (imem_resp),
    .imem_rdata     (imem_rdata),
    .pc             (pc),
    .pc_next        (pc_next),
    .redirect       (ctrl_take),
    .ctrl_target    (ctrl_target),
    .if_id_reg_next (if_id_reg_next)
  );

  id_stage id_stage_i (
    .if_id_reg      (if_id_reg),
    .id_ex_reg_next (id_ex_reg_next),
    .rs1_s          (rs1_s),
    .rs2_s          (rs2_s),
    .rs1_v          (rs1_v),
    .rs2_v          (rs2_v)
  );


  ex_stage ex_stage_i (
    .id_ex_reg       (id_ex_reg),
    .ex_mem_reg_next (ex_mem_reg_next),
    .dmem_rmask      (),
    .dmem_wmask      (),
    .dmem_wdata      (),

    // Forwarding Paths (Use for CP3)
    .ex_mem_fwd      (ex_fwd),
    .mem_wb_fwd      (mem_fwd),

    .ctrl_take       (ctrl_take),
    .ctrl_target     (ctrl_target)
  );

  mem_stage mem_stage_i (
    .ex_mem_reg      (ex_mem_reg),
    .mem_wb_reg_next (mem_wb_reg_next),
    .dmem_stall      (),
    .dmem_resp       (dmem_waiting),
    .dmem_rdata      (dmem_rdata),
    .hold_valid      (hold_valid),
    .hold_rdata      (hold_rdata)
  );

  always_ff @(posedge clk) begin
    if (rst) dmem_waiting <= 1'b0;
    else if (ex_mem_reg.valid && mem_enable && !dmem_resp) dmem_waiting <= 1'b1;
    else if (dmem_resp) dmem_waiting <= 1'b0;
  end

  // assign dmem_stall = ex_mem_reg.valid & (ex_mem_reg.mem_re | ex_mem_reg.mem_we) & ~dmem_resp & ~dmem_waiting;
  assign dmem_addr = {ex_mem_reg.mem_addr[31:2], 2'b00};
  assign dmem_rmask = (global_stall) ? ex_mem_reg.mem_rmask : '0;
  assign dmem_wmask = (global_stall) ? ex_mem_reg.mem_wmask : '0;
  assign dmem_wdata = ex_mem_reg.mem_wdata;

  wb_stage wb_stage_i (
    .mem_wb_reg     (mem_wb_reg),
    .wb_rd_v        (wb_rd_v),
    .wb_rd_s        (wb_rd_s),
    .wb_regf_we     (wb_regf_we)
  );

  logic use_rs1_wb, use_rs2_wb;
  always_comb begin
    use_rs1_wb = (mem_wb_reg.inst[6:0] == op_reg) || (mem_wb_reg.inst[6:0] == op_imm) || (mem_wb_reg.inst[6:0] == op_load) || (mem_wb_reg.inst[6:0] == op_store) ||
             (mem_wb_reg.inst[6:0] == op_br) ||
             (mem_wb_reg.inst[6:0] == op_jalr);
    use_rs2_wb = (mem_wb_reg.inst[6:0] == op_reg) || (mem_wb_reg.inst[6:0] == op_store) ||
             (mem_wb_reg.inst[6:0] == op_br);
  end

  function automatic logic [31:0] fwd_mux(
    input logic [4:0] src_idx,
    input logic [31:0] src_val
  );
    logic [31:0] r = src_val;
    if (src_idx != 5'd0) begin
      if (ex_fwd.valid && (ex_fwd.rd == src_idx))       r = ex_fwd.value;
      else if (mem_fwd.valid && (mem_fwd.rd == src_idx)) r = mem_fwd.value;
    end
    return r;
  endfunction

  logic        rvfi_valid;
  logic [63:0] rvfi_order;

  logic [31:0] rvfi_inst;
  logic [4:0]  rvfi_rs1_addr, rvfi_rs2_addr, rvfi_rd_addr;
  logic [31:0] rvfi_rs1_rdata, rvfi_rs2_rdata, rvfi_rd_wdata;
  logic [31:0] rvfi_pc_rdata, rvfi_pc_wdata;

  logic [31:0] rvfi_mem_addr, rvfi_mem_rdata, rvfi_mem_wdata;
  logic [3:0]  rvfi_mem_rmask, rvfi_mem_wmask;

  assign rvfi_valid = !rst && !global_stall && mem_wb_reg.valid;

  always_ff @(posedge clk) begin
    if (rst) begin
      hold_valid <= 1'b0;
      hold_rdata <= 32'h0;
    end else begin
    if (dmem_resp) begin
      hold_rdata <= dmem_rdata;
      hold_valid <= 1'b1;
    end
    if (!global_stall) hold_valid <= 1'b0;
    end
  end

  always_ff @(posedge clk) begin
    if (rst) rvfi_order <= '0;
    else if (rvfi_valid) rvfi_order <= rvfi_order + 1;
  end

  assign rvfi_inst = mem_wb_reg.inst;

  assign rvfi_rs1_addr = use_rs1_wb ? mem_wb_reg.rs1 : 5'd0;
  assign rvfi_rs1_rdata = use_rs1_wb ? mem_wb_reg.src1_eff : 32'b0;
  assign rvfi_rs2_addr = use_rs2_wb ? mem_wb_reg.rs2 : 5'd0;
  assign rvfi_rs2_rdata = use_rs2_wb ? mem_wb_reg.src2_eff : 32'b0;

  assign rvfi_rd_addr = mem_wb_reg.rd;
  assign rvfi_rd_wdata = wb_rd_v;

  assign rvfi_pc_rdata = mem_wb_reg.pc;
  assign rvfi_pc_wdata = mem_wb_reg.pc_next;

  assign rvfi_mem_addr = mem_wb_reg.mem_addr;
  assign rvfi_mem_rmask = mem_wb_reg.mem_rmask;
  assign rvfi_mem_wmask = mem_wb_reg.mem_wmask;
  assign rvfi_mem_rdata = mem_wb_reg.mem_rdata;
  assign rvfi_mem_wdata = mem_wb_reg.mem_wdata;

endmodule : cpu
