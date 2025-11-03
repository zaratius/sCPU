`timescale 1ns / 1ps


module alu (
    output reg [31:0] result,
    input [31:0] a,
    input [31:0] b,
    input [1:0] alu_op // 2'b00: ADD, 2'b01: SUB
);

    always @(*) begin
        case (alu_op)
            2'b00: result = a + b;
            2'b01: result = a - b;
            default: result = 32'hxxxxxxxx;
        endcase
    end

endmodule


module reg_file (
    output [31:0] read_data_1,
    output [31:0] read_data_2,
    input [4:0] read_addr_1,
    input [4:0] read_addr_2,
    input [4:0] write_addr,
    input [31:0] write_data,
    input write_en,
    input clk,
    input rst
);

    reg [31:0] registers [0:31];
    integer i;


    assign read_data_1 = (read_addr_1 == 5'b0) ? 32'b0 : //R0 ALWAYS =0
                         (write_en && (read_addr_1 == write_addr) && (write_addr != 5'b0)) ? write_data : 
                         registers[read_addr_1]; 


    assign read_data_2 = (read_addr_2 == 5'b0) ? 32'b0 : 
                         (write_en && (read_addr_2 == write_addr) && (write_addr != 5'b0)) ? write_data : //forward WB data
                         registers[read_addr_2]; //read from register

    //sync write 
    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < 32; i = i + 1) begin
                registers[i] <= 32'b0;
            end
        end else if (write_en && (write_addr != 5'b0)) begin
            registers[write_addr] <= write_data;
        end
    end

endmodule


module pipelined_cpu (
    input clk,
    input rst,
    input [31:0] instruction_in 
);

    parameter OP_ADD = 6'b000001;
    parameter OP_SUB = 6'b000010;


    reg [31:0] x_if_id_instruction;

    //ID/EX registers
    reg [1:0]  x_id_ex_alu_op;
    reg [31:0] x_id_ex_rs1_data;
    reg [31:0] x_id_ex_rs2_data;
    reg [4:0]  x_id_ex_rs1_addr; //forwarding
    reg [4:0]  x_id_ex_rs2_addr; //forwarding
    reg [4:0]  x_id_ex_rd_addr;
    reg        x_id_ex_reg_write;

    //EX/MEM REGISTERS
    reg [31:0] x_ex_mem_alu_result;
    reg [4:0]  x_ex_mem_rd_addr;
    reg        x_ex_mem_reg_write;

    //MEM/WB Registers
    reg [31:0] x_mem_wb_write_data; 
    reg [4:0]  x_mem_wb_rd_addr;
    reg        x_mem_wb_reg_write;


    //ID wires
    wire [5:0]  id_opcode;
    wire [4:0]  id_rs1_addr;
    wire [4:0]  id_rs2_addr;
    wire [4:0]  id_rd_addr;
    wire [31:0] id_rs1_data;
    wire [31:0] id_rs2_data;
    wire        id_reg_write;
    wire [1:0]  id_alu_op_ctrl;

    //EX wires
    wire [31:0] ex_alu_in_a;
    wire [31:0] ex_alu_in_b;
    wire [31:0] ex_alu_result;
    wire [1:0]  ex_forward_a_sel;
    wire [1:0]  ex_forward_b_sel;

    //WB WIRES
    wire [31:0] wb_write_data;
    wire [4:0]  wb_write_addr;
    wire        wb_write_en;

    //Instantiate Modules
    
    //Register File
    reg_file rf (
        .read_data_1(id_rs1_data),
        .read_data_2(id_rs2_data),
        .read_addr_1(id_rs1_addr),
        .read_addr_2(id_rs2_addr),
        .write_addr(wb_write_addr),
        .write_data(wb_write_data),
        .write_en(wb_write_en),
        .clk(clk),
        .rst(rst)
    );

    //ALU
    alu alu_inst (
        .result(ex_alu_result),
        .a(ex_alu_in_a),
        .b(ex_alu_in_b),
        .alu_op(x_id_ex_alu_op)
    );

	//IF
    always @(posedge clk) begin
        if (rst) begin
            x_if_id_instruction <= 32'b0; // NOP
        end else begin
            // NO INSTRUCTION MEMORY, JUST INPUT FROM TB :)
            x_if_id_instruction <= instruction_in;
        end
    end


	//ID
    //Combinational Decoder
    //R type format, i.e. [opcode,source register*2, destination register, (immediate data), i don't know what immediate data is]
    assign id_opcode     = x_if_id_instruction[31:26];
    assign id_rs1_addr   = x_if_id_instruction[25:21];
    assign id_rs2_addr   = x_if_id_instruction[20:16];
    assign id_rd_addr    = x_if_id_instruction[15:11];

    //Control Logic
    assign id_reg_write = (id_opcode == OP_ADD || id_opcode == OP_SUB);
    assign id_alu_op_ctrl = (id_opcode == OP_ADD) ? 2'b00 :
                            (id_opcode == OP_SUB) ? 2'b01 : 2'bxx;

    //ID/EX logic
    always @(posedge clk) begin
        if (rst) begin
            x_id_ex_alu_op    <= 2'b0;
            x_id_ex_rs1_data  <= 32'b0;
            x_id_ex_rs2_data  <= 32'b0;
            x_id_ex_rs1_addr  <= 5'b0;
            x_id_ex_rs2_addr  <= 5'b0;
            x_id_ex_rd_addr   <= 5'b0;
            x_id_ex_reg_write <= 1'b0;
        end else begin
            x_id_ex_alu_op    <= id_alu_op_ctrl;
            x_id_ex_rs1_data  <= id_rs1_data; // From reg file
            x_id_ex_rs2_data  <= id_rs2_data; // From reg file
            x_id_ex_rs1_addr  <= id_rs1_addr;
            x_id_ex_rs2_addr  <= id_rs2_addr;
            x_id_ex_rd_addr   <= id_rd_addr;
            x_id_ex_reg_write <= id_reg_write;
        end
    end


    //EX 
    // forwarding unit!!!! (solution of data hazards)!!! this is what went wrong in the prev. proj.
	//quick explanation:
    // 2'b00: fetch reg data
    // 2'b01: Forward data from MEM/WB register (2 cycles ago)
    // 2'b10: Forward data from EX/MEM register (1 cycle ago)
	

    // Forwarding for ALU Input 'A'
    assign ex_forward_a_sel = 
        // EX/MEM hazard: result from 1 inst. ago
        (x_ex_mem_reg_write && (x_ex_mem_rd_addr != 0) && (x_ex_mem_rd_addr == x_id_ex_rs1_addr)) ? 2'b10 :
        
        // MEM/WB hazard: result from 2 insts ago
        (x_mem_wb_reg_write && (x_mem_wb_rd_addr != 0) && (x_mem_wb_rd_addr == x_id_ex_rs1_addr)) ? 2'b01 :
        
        //else No hazard
        2'b00;

    // Forwarding for ALU Input 'B'
    assign ex_forward_b_sel = 
        // EX/MEM hazard
        (x_ex_mem_reg_write && (x_ex_mem_rd_addr != 0) && (x_ex_mem_rd_addr == x_id_ex_rs2_addr)) ? 2'b10 :
        
        // MEM/WB hazard
        (x_mem_wb_reg_write && (x_mem_wb_rd_addr != 0) && (x_mem_wb_rd_addr == x_id_ex_rs2_addr)) ? 2'b01 :
        
        // No hazard
        2'b00;


    //ALU input
    //selects the correct data for input of ALU
    assign ex_alu_in_a = (ex_forward_a_sel == 2'b00) ? x_id_ex_rs1_data :
                         (ex_forward_a_sel == 2'b01) ? x_mem_wb_write_data :
                         (ex_forward_a_sel == 2'b10) ? x_ex_mem_alu_result :
                         32'hxxxxxxxx; // Default

    assign ex_alu_in_b = (ex_forward_b_sel == 2'b00) ? x_id_ex_rs2_data :
                         (ex_forward_b_sel == 2'b01) ? x_mem_wb_write_data :
                         (ex_forward_b_sel == 2'b10) ? x_ex_mem_alu_result :
                         32'hxxxxxxxx; // Default

    // EX/MEM logic
    always @(posedge clk) begin
        if (rst) begin
            x_ex_mem_alu_result <= 32'b0;
            x_ex_mem_rd_addr    <= 5'b0;
            x_ex_mem_reg_write  <= 1'b0;
        end else begin
            x_ex_mem_alu_result <= ex_alu_result; //ALU result
            x_ex_mem_rd_addr    <= x_id_ex_rd_addr;
            x_ex_mem_reg_write  <= x_id_ex_reg_write;
        end
    end

    //MEM
    // If we had to load/store this stage should access data memory

    // MEM/WB logic
    always @(posedge clk) begin
        if (rst) begin
            x_mem_wb_write_data <= 32'b0;
            x_mem_wb_rd_addr    <= 5'b0;
            x_mem_wb_reg_write  <= 1'b0;
        end else begin
            x_mem_wb_write_data <= x_ex_mem_alu_result;
            x_mem_wb_rd_addr    <= x_ex_mem_rd_addr;
            x_mem_wb_reg_write  <= x_ex_mem_reg_write;
        end
    end

    //WB
    //write back to register file
    assign wb_write_data = x_mem_wb_write_data;
    assign wb_write_addr = x_mem_wb_rd_addr;
    assign wb_write_en   = x_mem_wb_reg_write;

endmodule
