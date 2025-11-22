1. Code Changes                                                                                                                                                               

1. Fix Segmented Memory Implementation                                                                                                                                        

 • src/cpu_top.sv:                                                                                                                                                            
    • Instantiate the segment_regs module.                                                                                                                                    
    • Connect the mmio_we, mem_alu_result (as mmio_addr), and mmio_write_data signals to the segment_regs instance.                                                           
    • Create two new wires for the cs and ds outputs from the segment_regs instance.                                                                                          
 • src/fetch_stage.sv:                                                                                                                                                        
    • Add an input logic [7:0] cs_in port.                                                                                                                                    
    • Remove the line logic [7:0] cs_reg;.                                                                                                                                    
    • In the pc_unit instantiation, connect cs_in to the .cs port.                                                                                                            
    • In the if_phys_addr_out assignment, use cs_in instead of cs_reg.                                                                                                        
 • src/mem_stage.sv:                                                                                                                                                          
    • Add an input logic [7:0] ds_in port.                                                                                                                                    
    • Remove the line logic [7:0] ds_reg = 8'h00;.                                                                                                                            
    • In the phys_addr_out assignment, use ds_in instead of ds_reg.                                                                                                           
 • cpu_top.sv (again):                                                                                                                                                        
    • Connect the new cs wire to the fetch_stage_inst's cs_in port.                                                                                                           
    • Connect the new ds wire to the mem_stage_inst's ds_in port.                                                                                                             

2. Fix Conditional Execution for Non-Branch Instructions                                                                                                                      

 • src/execute_stage.sv:                                                                                                                                                      
    • The flags_out signal from the ALU is already an output of the execute_stage. No change is needed here.                                                                  
 • src/decode_stage.sv:                                                                                                                                                       
    • Add an input logic [3:0] flags_in port.                                                                                                                                 
    • In the decoder instantiation, change .flags(4'b0000) to .flags(flags_in).                                                                                               
 • src/cpu_top.sv:                                                                                                                                                            
    • Connect the ex_flags wire (output of execute_stage_inst) to the decode_stage_inst's new flags_in port.                                                                  

3. Fix Flag Setting for CPY, SHR, SHL                                                                                                                                         

 • src/alu.sv:                                                                                                                                                                
    • In the final always_comb block, modify the case statement.                                                                                                              
    • Separate OP_CPY, OP_SHR, and OP_SHL from the OP_AND, OP_OR, etc. group.                                                                                                 
    • Add a new case for OP_CPY, OP_SHR, OP_SHL that sets the result but clears the flags, similar to LDI.                                                                    
                                                                                                                                                                              
      // ... inside case (op)                                                                                                                                                 
          OP_CPY, OP_SHR, OP_SHL: begin                                                                                                                                       
              result = logic_result;                                                                                                                                          
              flags = 4'b0000;                                                                                                                                                
          end                                                                                                                                                                 
      // ...                                                                                                                                                                  
                                                                                                                                                                              
    • Remove OP_CPY, OP_SHR, and OP_SHL from the existing logic group case.                                                                                                   

4. Implement Conditional HLT and NOP                                                                                                                                          

 • src/decoder.sv:                                                                                                                                                            
    • Add a new output: output logic halt_request.                                                                                                                            
    • In the always_comb block, add a specific case for OP_HLT.                                                                                                               
                                                                                                                                                                              
      // ... inside always_comb                                                                                                                                               
      halt_request = 1'b0;                                                                                                                                                    
      case (opcode)                                                                                                                                                           
          OP_HLT: begin                                                                                                                                                       
              halt_request = cond_met;                                                                                                                                        
          end                                                                                                                                                                 
          // ... other cases                                                                                                                                                  
          default: begin                                                                                                                                                      
              // Remove the `if (opcode != OP_HLT)` check                                                                                                                     
              illegal_op_exception = 1'b1;                                                                                                                                    
          end                                                                                                                                                                 
      // ...                                                                                                                                                                  
                                                                                                                                                                              
 • src/decode_stage.sv:                                                                                                                                                       
    • Add a new output: output logic dec_halt_request.                                                                                                                        
    • Connect this to the decoder instance's halt_request output.                                                                                                             
 • src/id_ex_reg.sv:                                                                                                                                                          
    • Add input logic halt_request_in and output logic halt_request_out.                                                                                                      
    • In the always_ff block, reset it to 0, flush it to 0, and propagate it when not stalled.                                                                                
 • src/cpu_top.sv:                                                                                                                                                            
    • Add logic id_halt_request and logic ex_halt_request wires.                                                                                                              
    • Connect decode_stage_inst.dec_halt_request to id_halt_request.                                                                                                          
    • Connect id_ex_reg_inst's new halt_request_in and halt_request_out ports.                                                                                                
    • Add a register to latch the halt state: logic is_halted_reg;.                                                                                                           
    • Add logic to control the new register:                                                                                                                                  
                                                                                                                                                                              
      always_ff @(posedge clk_133 or posedge controller_reset) begin                                                                                                          
          if (controller_reset)                                                                                                                                               
              is_halted_reg <= 1'b0;                                                                                                                                          
          else if (ex_halt_request)                                                                                                                                           
              is_halted_reg <= 1'b1;                                                                                                                                          
      end                                                                                                                                                                     
                                                                                                                                                                              
    • Modify the pipeline_stall assignment to include the new halt register: assign pipeline_stall = mem_stall | cpu_is_halted | is_halted_reg;.                              

──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
2. ISA Document Changes (docs/ProjectPhoenix_ISA.md)                                                                                                                          

1. Update B (Branch) Instruction Description                                                                                                                                  

 • In section 5.0 Instruction Set Summary, modify the "Operation" for the B instruction to reflect the implemented register-indirect branch.                                  
    • Change From: if(Cond) PC = PC + 1 + Rs                                                                                                                                  
    • Change To: if(Cond) PC = Rs                                                                                                                                             

2. Update Flag Setting Behavior                                                                                                                                               

 • In section 5.0 Instruction Set Summary, update the "Flags" column for CPY, SHR, and SHL. Since the implementation will now clear flags for these instructions, you could   
   represent this as Z,N,C,V=0 or simply state that flags are cleared.                                                                                                        
    • Change From: -                                                                                                                                                          
    • Change To: Flags Cleared (or similar)                                                                                                                                   

3. Update HLT Instruction and Add NOP                                                                                                                                         

 • In section 4.5 C-Type (Control), change the description.                                                                                                                   
    • Change From: Used for HLT. [Opcode 15:12] [Unused 11:0]                                                                                                                 
    • Change To: Used for HLT. [Opcode 15:12] [Cond 11:8] [Unused 7:0]                                                                                                        
 • In section 5.0 Instruction Set Summary, update the HLT entry.                                                                                                              
    • Change Mnemonic: from HLT to HLT (conditional).                                                                                                                         
    • Change Format: from C to C.                                                                                                                                             
    • Change Operation: from Halt execution to if(Cond) Halt Execution.                                                                                                       
 • Add a note to the document (perhaps after the instruction summary) explaining the new NOP mechanism.                                                                       
    • Example Note: "The HLT instruction is conditional. To perform an unconditional halt, use HLTAL. The canonical NOP (No Operation) instruction is HLTNV (HLT with a Never 
      condition), which guarantees the halt condition is never met."  
