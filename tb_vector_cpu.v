`timescale 1ns / 1ps

`define R_TYPE(op, rd, rs1, rs2) {op, rs1, rs2, rd, 11'b0}

module tb_pipelined_cpu;

    reg clk;
    reg rst;
    reg [3:0] pc;
    reg [31:0] instruction_memory [0:15];
    
    wire [31:0] current_instruction;
    
    parameter OP_ADD = 6'b000001;
    parameter OP_SUB = 6'b000010;
    parameter OP_NOP = 6'b000000; // NOP

    pipelined_cpu dut (
        .clk(clk),
        .rst(rst),
        .instruction_in(current_instruction)
    );

    always #5 clk = ~clk;

    assign current_instruction = instruction_memory[pc];
    
    always @(posedge clk) begin
        if (rst) begin
            pc <= 0;
        end else if (pc < 10) begin 
            pc <= pc + 1;
        end
    end

    //Test
    initial begin
        $display("--- Testbench Started ---");
        
        clk = 0;
        rst = 1;
        
        dut.rf.registers[1] = 32'd10; // R1 = 10
        dut.rf.registers[2] = 32'd20; // R2 = 20
        
        //Program:
        //R3 = R1 + R2  (R3 = 10 + 20 = 30)
        instruction_memory[0] = `R_TYPE(OP_ADD, 5'd3, 5'd1, 5'd2);
  
        //R4 = R3 + R1  (R4 = 30 + 10 = 40)
        //HAZARD: R3 1 cycle ago
        instruction_memory[1] = `R_TYPE(OP_ADD, 5'd4, 5'd3, 5'd1);
        
        // R5 = R4 - R2  (R5 = 40 - 20 = 20)
        //HAZARD: R4 1 cycle ago
        instruction_memory[2] = `R_TYPE(OP_SUB, 5'd5, 5'd4, 5'd2);
        
        // R6 = R5 + R3  (R6 = 20 + 30 = 50)
        //HAZARD: R5 1 cycle ago and R3 3 cycles ago.
        instruction_memory[3] = `R_TYPE(OP_ADD, 5'd6, 5'd5, 5'd3);

        //flusbing pipeline 
        instruction_memory[4] = `R_TYPE(OP_NOP, 0, 0, 0);
        instruction_memory[5] = `R_TYPE(OP_NOP, 0, 0, 0);
        instruction_memory[6] = `R_TYPE(OP_NOP, 0, 0, 0);
        instruction_memory[7] = `R_TYPE(OP_NOP, 0, 0, 0);
        instruction_memory[8] = `R_TYPE(OP_NOP, 0, 0, 0);
        instruction_memory[9] = `R_TYPE(OP_NOP, 0, 0, 0);

        #10;
        rst = 0;
        $display("--- Reset De-asserted, CPU Running ---");


        @(posedge clk);
        $display("--- Loading initial register values ---");
        dut.rf.registers[1] = 32'd10; // R1 = 10
        dut.rf.registers[2] = 32'd20; // R2 = 20
        
        #150; 

        //check 
        $display("--- CPU Halted, Checking Results ---");
        
        $display("R1 (init) : Expected=10, Got=%d", dut.rf.registers[1]);
        $display("R2 (init) : Expected=20, Got=%d", dut.rf.registers[2]);
        $display("R3 (R1+R2)  : Expected=30, Got=%d", dut.rf.registers[3]);
        $display("R4 (R3+R1)  : Expected=40, Got=%d", dut.rf.registers[4]);
        $display("R5 (R4-R2)  : Expected=20, Got=%d", dut.rf.registers[5]);
        $display("R6 (R5+R3)  : Expected=50, Got=%d", dut.rf.registers[6]);
        
        $finish;
    end

endmodule

