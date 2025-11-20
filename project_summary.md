=======                                                                                                                                                                       
# Project Phoenix: CPU Design Summary                                                                                                                                         
                                                                                                                                                                              
## Project Context for AI Analyst                                                                                                                                             
                                                                                                                                                                              
This document provides a high-level summary of the Project Phoenix CPU's architecture and Verilog module structure as of the last working session.                            
                                                                                                                                                                              
To resume work and determine the next task, please ask the user to provide the contents of the following files:                                                               
1.  `docs/TODO.md`                                                                                                                                                            
2.  `docs/Checkpoints.md`                                                                                                                                                     
                                                                                                                                                                              
Based on the completed items in those files, you can identify the next checkpoint and proceed with the implementation.                                                        
                                                                                                                                                                              
---                                                                                                    

                                                                                                                                                                              
### Current Status & Next Steps                                                                                                                                               
                                                                                                                                                                              
**Status:**
*   Implementation of basic exception handling for illegal opcodes is complete (Checkpoint 19).
*   The pipeline testbench (`tb_cpu_pipeline.sv`) has been updated to verify this feature by executing an illegal instruction.
*   The exception test is currently **FAILING** in simulation. The test output indicates that the pipeline flush signals are not being asserted correctly, and the PC is not jumping to the exception vector as expected.

**Next Task:**
*   The immediate priority is to debug the exception handling logic within the CPU pipeline. The `tb_cpu_pipeline.sv` test should be used to identify and fix the errors until the illegal opcode test passes successfully.

                                                                                                                                                                              
### CPU Architecture Summary                                                                                                                                                  
                                                                                                                                                                              
The project implements a 5-stage pipelined CPU (Fetch, Decode, Execute, Memory, Writeback) for the custom Phoenix ISA. It features a segmented memory architecture to generate
24-bit physical addresses. The pipeline includes a **Hazard Unit** for stalling on load-use dependencies and a **Forwarding Unit** to handle data hazards for ALU operations. 
                                                                                                                                                                              
### Module Breakdown                                                                                                                                                          
                                                                                                                                                                              
**Top-Level Modules:**                                                                                                                                                        
*   `cpu_top.sv`: Integrates all pipeline stages, registers, and control units.                                                                                               
*   `l1_cache.sv`: A direct-mapped, write-through L1 cache that interfaces between the CPU and external memory.                                                               
*   `sdram_controller.sv`: A state machine that manages initialization and read/write commands for external SDRAM.                                                            
                                                                                                                                                                              
**Core CPU Components:**                                                                                                                                                      
*   `pc_unit.sv`: Manages the program counter with support for incrementing, branching, and stalling.                                                                         
*   `reg_file.sv`: A 16x16-bit register file with two asynchronous read ports and one synchronous write port.                                                                 
*   `segment_regs.sv`: Contains the 8-bit Code Segment (CS) and Data Segment (DS) registers, updated via MMIO.                                                                
*   `alu.sv`: A combinatorial ALU that performs arithmetic, logical, and shift operations.                                                                                    
*   `decoder.sv`: Decodes instructions to generate control signals for the pipeline.                                                                                          
*   `ram_internal.sv`: A simple 4K x 16-bit single-port synchronous-write RAM for internal data memory.                                                                       
                                                                                                                                                                              
**Pipeline Stage and Control Modules:**                                                                                                                                       
*   `fetch_stage.sv`: Contains the `pc_unit` and a mock instruction ROM.                                                                                                      
*   `decode_stage.sv`: Contains the `decoder` and `reg_file`.                                                                                                                 
*   `execute_stage.sv`: Contains the `alu` and multiplexers for forwarding logic.                                                                                             
*   `mem_stage.sv`: Contains the `ram_internal` for data memory access.                                                                                                       
*   `if_id_reg.sv`, `id_ex_reg.sv`, `ex_mem_reg.sv`, `mem_wb_reg.sv`: Pipeline registers that separate the stages and handle stall/flush signals.                             
*   `hazard_unit.sv`: Detects load-use hazards and controls pipeline stalls and flushes.                                                                                      
*   `forwarding_unit.sv`: Detects data dependencies and provides control signals for forwarding paths.  
