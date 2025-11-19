# Project Phoenix V3: Granular Task Breakdown

This document expands the "Agile Todo List" into specific, actionable engineering tasks. Use this as a checklist.

## Architecture Definition (Prerequisites)

### Checkpoint 0: ISA & System Specification
- **Goal:** Formally define the instruction set and memory architecture.
- **Files Required:** `docs/ISA.md`, `docs/MemoryMap.md`
- **Sub-Tasks:**
    1. [ ] **ISA:** Define all instruction formats (R-Type, I-Type, J-Type), opcodes, and behavior. Specify immediate formats and conditional logic.
    2. [ ] **Memory Map:** Create a system memory map defining address ranges for internal RAM, MMIO peripherals, and external memory.
- **Verification:** N/A (Documentation task).

## Phase 1: The "Math Engine" (Combinatorial Logic)

### Checkpoint 1: Basic ALU (Arithmetic)

- **Goal:** A combinatorial block that performs math and outputs flags.
    
- **Files Required:** `alu.sv`, `tb_alu.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Define module ports: `A`, `B` (16-bit), `Op` (4-bit), `Result` (16-bit), `Flags` (4-bit).
        
    2. [ ] Create `always_comb` block.
        
    3. [ ] Implement `case(Op)` statement for:
        
        - `ADD` (0100)
            
        - `SUB` (0101)
            
        - `AND` (1000), `OR` (1001), `XOR` (1010), `INV` (1011).
            
        - `CPY` (0001).
            
    4. [ ] **Flag Logic:**
        
        - `Z` (Zero): `(Result == 0)`. Set for all operations.
            
        - `N` (Negative): `Result[15]`. Set for all operations.
            
        - `C` (Carry): For `ADD`, this is the carry-out of the 16th bit. For `SUB`, this is the *borrow*, where `C=1` means no borrow occurred.
            
        - `V` (Overflow): For `ADD`: `(A[15] & B[15] & ~Result[15]) | (~A[15] & ~B[15] & Result[15])`. For `SUB`: `(A[15] & ~B[15] & ~Result[15]) | (~A[15] & B[15] & Result[15])`.
        
        - For logical ops (`AND, OR, XOR, INV`): `C` and `V` flags are cleared to 0.
            
    5. [ ] Create `tb_alu.sv`: Instantiate ALU, drive inputs with `#10` delays.
        
- **Verification:** Waveform must show correct hex results and flags changing instantly with inputs.
    

### Checkpoint 2: The Shifter

- **Goal:** Add shifting capabilities to the ALU.
    
- **Files Required:** `alu.sv` (update), `tb_alu.sv` (update)
    
- **Sub-Tasks:**
    
    1. [ ] Add `SHR` (1100) case: `Result = A >> B[3:0]`.
        
    2. [ ] Add `SHL` (1101) case: `Result = A << B[3:0]`.
        
    3. [ ] Update Testbench: Add test vectors for shifting 0x1 by 4, 8, and 12 positions.
        
- **Verification:** Ensure logical shifts (zeros shifted in).
    

### Checkpoint 3: The Register File

- **Goal:** Dual-port read, single-port write storage using Flip-Flops.
    
- **Files Required:** `reg_file.sv`, `tb_reg_file.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Define storage: `logic [15:0] registers [15:0];`.
        
    2. [ ] **Read Logic:** Assign `rd_data_a = registers[rd_addr_a]` (Combinatorial/Asynch read is preferred for MIPS-style pipelines, though synchronous is safer for FPGAs. Let's stick to **Asynch Read** for simplicity in V3, using LEs).
        
    3. [ ] **Write Logic:** `always_ff @(posedge clk)`: If `we` is high and `wr_addr != 0`, write data.
        
    4. [ ] **Hardwire R0:** Ensure writing to address 0 does nothing.
        
- **Verification:** Write to R1, read from R1 immediately. Write to R0, read 0.
    

### Checkpoint 4: Segment Registers

- **Goal:** Store the upper 8 bits for Address Extension.
    
- **Files Required:** `segment_regs.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Define registers: `logic [7:0] CS`, `logic [7:0] DS`.
        
    2. [ ] Create MMIO Write interface: If address == `0xFFF0`, update CS. If `0xFFF1`, update DS.
        
    3. [ ] Reset logic: Set both to `0x00` on reset.
        
- **Verification:** Simulate a reset, then a write, then check outputs.
    

## Phase 2: The Control Logic

### Checkpoint 5: The Decoder

- **Goal:** The brain that translates opcodes to control signals.
    
- **Files Required:** `decoder.sv`, `tb_decoder.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Define Control Signals: `ALUOp`, `RegWrite`, `MemWrite`, `MemRead`, `Branch`, `ALUSrc`, `MemToReg`, `PC_Src`.
        
    2. [ ] **Opcode Decoding:** Map `Instr[15:12]` to these signals.
        
    3. [ ] **Condition Check:** Create a sub-block that inputs `Flags` and `Instr[11:8]` (Cond) and outputs `CondMet`.
        
    4. [ ] **Gating:** `RegWrite = (Decoded_RegWrite & CondMet)`. (If condition fails, don't write).
        
    5. [ ] **Branch Logic:** The branch decision is made in this stage. If a branch is taken (`Branch` signal is high and `CondMet` is true), the decoder must signal the PC Unit and Hazard Unit to handle the control flow change.
        
    6. [ ] **Immediate Extractor:** Generate different immediate formats based on instruction type (as defined in the ISA). Example formats:
        - `Imm_S4`: `{ {12{Instr[3]}}, Instr[3:0] }` (Sign-extended 4-bit for I-type arithmetic).
        - `Imm_B8`: `{ {8{Instr[7]}}, Instr[7:0] }` (Sign-extended 8-bit for branch offsets).
        
- **Verification:** Test Conditional Logic. Instruction `ADD EQ` should only assert `RegWrite` if `Z` flag input is 1.
    

### Checkpoint 6: Program Counter Logic

- **Goal:** Manage the Instruction Pointer.
    
- **Files Required:** `pc_unit.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Define `PC` register (16-bit).
        
    2. [ ] **Next PC Logic:** Use `PC_Src` from decoder to select next PC. E.g., `PC_Next = (PC_Src == 'BRANCH') ? (PC + 1 + Offset) : (PC + 1)`.
        
    3. [ ] Output `Physical_PC = {CS, PC}`.
        
- **Verification:** Check wrapping (0xFFFF -> 0x0000) and Branching logic.
    

## Phase 3: The Pipeline Construction

### Checkpoint 7: Fetch & Decode Stages

- **Goal:** The first two pipeline stages.
    
- **Files Required:** `fetch_stage.sv`, `decode_stage.sv`, `if_id_reg.sv`, `cpu_tb.sv`
    
- **Sub-Tasks:**
    
    1. [ ] **Fetch:** Instantiate `pc_unit`. Create a `case` statement (Mock ROM) returning machine code for 3-4 instructions.
        
    2. [ ] **IF/ID Register:** Simple D-Flip-Flop for `Instr` and `PC`.
        
    3. [ ] **Decode:** Instantiate `decoder` and `reg_file`. Connect `Instr` fields to inputs.
        
    4. [ ] **Top Level:** Wire Fetch -> IF/ID -> Decode.
        
- **Verification:** See an instruction flow from the Mock ROM to the Decoder outputs.
    

### Checkpoint 8: Execute & Writeback Stages

- **Goal:** Close the loop (Execute data and save to registers).
    
- **Files Required:** `execute_stage.sv`, `id_ex_reg.sv`, `ex_wb_reg.sv`
    
- **Sub-Tasks:**
    
    1. [ ] **ID/EX Register:** Pass `ReadData1`, `ReadData2`, `Imm`, `ControlSignals` to EX.
        
    2. [ ] **Execute:** Instantiate `alu`. Mux operands (Reg vs Imm).
        
    3. [ ] **EX/WB Register:** Pass `ALUResult` and `Rd` (Destination Reg) to WB.
        
    4. [ ] **Writeback:** Connect `ALUResult` back to `reg_file.w_data`.
        
- **Verification:** Run the Mock ROM code. Verify R1, R2, R3 update correctly in the Register File.
    

## Phase 4: Memory & Hazards

### Checkpoint 9: Internal Memory (LDR/STR)

- **Goal:** Add Data Memory support.
    
- **Files Required:** `mem_stage.sv`, `ram_internal.sv`
    
- **Sub-Tasks:**
    
    1. [ ] **RAM:** Create a module inferring M9K blocks (`logic [15:0] mem [0:4095]`).
        
    2. [ ] **MEM Stage:** Connect ALU Result to RAM Address. Connect Reg Data to RAM Write Data.
        
    3. [ ] **WB Mux:** In Writeback, add a mux: `WriteData = MemToReg ? MemData : ALUResult`.
        
- **Verification:** `STR` a value, then `LDR` it back.
    

### Checkpoint 10: Hazard Unit (Stalling)

- **Goal:** Prevent pipeline crashes on dependencies.
    
- **Files Required:** `hazard_unit.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Detect **Data Hazard (Load-Use):** If `ID_EX.MemRead` is true and `ID_EX.Rd` matches a source register in `IF_ID`, stall the pipeline.
        
    2. [ ] Detect **Control Hazard (Branch Taken):** If a branch is taken in the Decode stage, flush the instruction that was incorrectly fetched.
        
    3. [ ] **Stall/Flush Logic:** Output signals like `stall_PC`, `stall_IF_ID`, and `flush_IF_ID` to control the pipeline registers.
        
    3. [ ] Connect these signals to the pipeline registers.
        
- **Verification:** Trace a Load-Use dependency. Ensure 1 "bubble" (NOP) is inserted.
    

### Checkpoint 11: Forwarding Unit (Speed)

- **Goal:** Bypassing results to EX stage.
    
- **Files Required:** `forwarding_unit.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Compare `ID_EX.Rs` with `EX_MEM.Rd` and `MEM_WB.Rd`.
        
    2. [ ] Generate `ForwardA` and `ForwardB` mux selects (00=Reg, 01=MemStage, 10=WBStage).
        
    3. [ ] Update `execute_stage` to use these muxes on ALU inputs.
        
- **Verification:** Run back-to-back arithmetic instructions. Ensure no stalls occur.
    

## Phase 5: The External World

### Checkpoint 12: SDRAM Controller State Machine

- **Goal:** The complex logic for the Hynix chip.
    
- **Files Required:** `sdram_controller.sv`, `sdram_tb.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Defines States: `INIT`, `IDLE`, `ACTIVATE`, `READ`, `WRITE`, `PRECHARGE`, `REFRESH`.
        
    2. [ ] Implement **Initialization Sequence** (Precharge All -> 8x Refresh -> Mode Register Set).
        
    3. [ ] Implement **Auto-Refresh** timer (every 15us).
        
    4. [ ] Implement simple Read/Write bursts.
        
- **Verification:** Simulation must show correct command sequences on `RAS`, `CAS`, `WE` pins.
    

### Checkpoint 13: The Cache

- **Goal:** Bridge CPU and SDRAM.
    
- **Files Required:** `l1_cache.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Create Tag RAM and Data RAM (M9K).
        
    2. [ ] **State Machine:** `IDLE` -> `COMPARE` -> `ALLOCATE` (on miss).
        
    3. [ ] Connect to SDRAM Controller.
        
- **Verification:** Miss causes SDRAM activity. Hit returns in 1 cycle.
    

### Checkpoint 14: Final System Top

- **Goal:** Full FPGA deployment.
    
- **Files Required:** `top.sv`, `ProjectPhoenix.qsf` (Pin assignments)
    
- **Sub-Tasks:**
    
    1. [ ] Instantiate PLL (133MHz).
        
    2. [ ] Connect CPU, Cache, SDRAM Controller.
        
    3. [ ] Map `segment_regs` and MMIO logic to physical pins (LEDs).
        
    4. [ ] **Timing Constraints:** Set up `.sdc` file for 133MHz.
        
- **Verification:** Blink an LED via code running from SDRAM.

## Phase 6: Interrupts & Exceptions

### Checkpoint 15: Basic Exception Handling
- **Goal:** Implement a basic mechanism for handling illegal instructions or memory faults.
- **Files Required:** `cpu_top.sv` (update), `exception_logic.sv`
- **Sub-Tasks:**
    1. [ ] Define exception causes (e.g., illegal instruction, misaligned access).
    2. [ ] Add `Cause` and `EPC` (Exception Program Counter) CSRs (Control/Status Registers).
    3. [ ] On exception detection, flush the pipeline and force the PC to a single exception handler address.
    4. [ ] Implement a simple handler routine in the boot ROM that can identify the cause.
- **Verification:** Execute an undefined instruction and verify the PC jumps to the handler address.
