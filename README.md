# sCPU

5-Stage Pipelined Scalar CPU (sCPU)



This project implements a classic 5-stage pipelined scalar processor in Verilog, designed and simulated using Vivado 2019.2. The primary focus of this implementation is the robust handling of Data Hazards through multiple forwarding paths.



Architecture Overview



The CPU follows the standard RISC pipeline architecture:



IF (Instruction Fetch): Fetches instructions (provided via the testbench in this implementation).



ID (Instruction Decode): Decodes the opcode and reads data from the register file.



EX (Execute): Performs arithmetic operations using the ALU.



MEM (Memory): Pass-through stage for ALU results (architected for future Load/Store expansion).



WB (Write Back): Writes results back to the Register File.



Instruction Set \& Format



The CPU supports R-type instructions with the following 32-bit format:

\[Opcode(31:26)] \[rs1(25:21)] \[rs2(20:16)] \[rd(15:11)] \[Unused(10:0)]



Instruction



Opcode



Description



ADD



000001



Add rs1 and rs2, store result in rd



SUB



000010



Subtract rs2 from rs1, store result in rd



NOP



000000



No Operation



Data Hazard Detection \& Resolution



To maintain high throughput without stalling the pipeline, this design implements two layers of data hazard resolution:



1\. The Forwarding Unit (EX Stage)



The forwarding unit detects Read-After-Write (RAW) hazards by comparing the source registers in the EX stage with the destination registers in the MEM and WB stages.



EX/MEM Forwarding: Forwards results from the previous instruction immediately after calculation.



MEM/WB Forwarding: Forwards results from two instructions ago.



2\. Internal Register File Forwarding



A common hazard occurs when an instruction in the ID stage tries to read a register that is being written to in the WB stage during the same clock cycle. The reg\_file module includes internal logic to detect this and forward the write\_data directly to the read\_data ports.



Module Descriptions



alu: Performs 32-bit addition and subtraction.



reg\_file: 32x32-bit register file. R0 is hardwired to zero. Includes asynchronous read and synchronous write.



pipelined\_cpu: The top-level module containing pipeline registers and hazard detection logic.



Simulation \& Testing



The provided testbench (tb\_scalar\_cpu.v) validates the CPU by running a program specifically designed to trigger consecutive data hazards:



R3 = R1 + R2  // Baseline

R4 = R3 + R1  // Hazard: R3 is still in the pipeline

R5 = R4 - R2  // Hazard: R4 is still in the pipeline

R6 = R5 + R3  // Multi-hazard: R5 (1 cycle ago) and R3 (3 cycles ago)





How to Run



Add scalar\_cpu.v as a Design Source in Vivado 2019.2.



Add tb\_scalar\_cpu.v as a Simulation Source.



Run Behavioral Simulation.



Check the Tcl Console for the "Got" vs "Expected" output logs.

