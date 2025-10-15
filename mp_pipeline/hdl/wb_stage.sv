module wb_stage
import rv32i_types::*;
(
  input mem_wb_t      mem_wb_reg,
  output logic [31:0] wb_rd_v,
  output logic [4:0]  wb_rd_s,
  output logic        wb_regf_we
);
  always_comb begin
    // Add Regfile write logic here!
    wb_rd_v = mem_wb_reg.wb_value;
    wb_rd_s = mem_wb_reg.rd;
    wb_regf_we = mem_wb_reg.valid && mem_wb_reg.rd_we && (mem_wb_reg.rd != 5'd0);
  end
endmodule : wb_stage
