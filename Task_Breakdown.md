# Project Phoenix V3: Granular Task Breakdown

This document expands the "Agile Todo List" into specific, actionable engineering tasks. Use this as a checklist.

## Architecture Definition (Prerequisites)

### Checkpoint 0: ISA & System Specification
- **Goal:** Formally define the instruction set and memory architecture.
- **Files Required:** `docs/ISA.md`, `docs/MemoryMap.md`
- **Sub-Tasks:**
    1. [ ] **ISA:** Define all instruction formats (R-Type, I-Type, J-Type), opcodes, and behavior. Specify immediate formats, conditional logic, and **Stack Pointer (SP) convention**.
    2. [ ] **Memory Map:** Create a system memory map defining address ranges for internal RAM, MMIO peripherals (like UART), and external memory. Define a simple bus/interconnect architecture to route memory requests.
    3. [ ] **Toolchain:** Create a basic assembler (`phoenix-as`) to convert assembly mnemonics to machine code.
- **Verification:** N/A (Documentation/Tooling task).

## Phase 1: The "Math Engine" (Combinatorial Logic)

### Checkpoint 1: Basic ALU (Arithmetic)

- **Goal:** A combinatorial block that performs math and outputs flags.
    
- **Files Required:** `alu.sv`, `tb_alu.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Define module ports: `A`, `B` (16-bit), `Imm` (4-bit, for shifts), `Op` (4-bit), `Result` (16-bit), `Flags` (4-bit).
        
    2. [ ] Create `always_comb` block.
        
    3. [ ] Implement `case(Op)` statement for:
        
        - `ADD` (0100)
            
        - `SUB` (0101)
            
        - `AND` (1000), `OR` (1001), `XOR` (1010)
        
        - `INV` (1011): `Result = ~A` (Operand `B` is ignored).
            
        - `CPY` (0001): `Result = B` (Pass-through `Rs`).
            
    4. [ ] **Flag Logic:**
        
        - `Z` (Zero): `(Result == 0)`. Set for all operations.
            
        - `N` (Negative): `Result[15]`. Set for all operations.
            
        - `C` (Carry): For `ADD`, this is the carry-out of the 16th bit. For `SUB`, this is the *borrow*, where `C=1` means no borrow occurred.
            
        - `V` (Overflow): For `ADD`: `(A[15] & B[15] & ~Result[15]) | (~A[15] & ~B[15] & Result[15])`. For `SUB`: `(A[15] & ~B[15] & ~Result[15]) | (~A[15] & B[15] & Result[15])`.
        
        - For logical ops (`AND, OR, XOR, INV`): `C` and `V` flags are cleared to 0.
        
        - For `CPY`: `C` and `V` flags should be unaffected.
            
    5. [ ] Create `tb_alu.sv`: Instantiate ALU, drive inputs with `#10` delays.
        
- **Verification:** Waveform must show correct hex results and flags changing instantly with inputs.
    

### Checkpoint 2: The Shifter

- **Goal:** Add shifting capabilities to the ALU.
    
- **Files Required:** `alu.sv` (update), `tb_alu.sv` (update)
    
- **Sub-Tasks:**
    
    1. [ ] Add `SHR` (1100) case: `Result = A >> Imm`.
        
    2. [ ] Add `SHL` (1101) case: `Result = A << Imm`.
        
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
        
    4. [ ] **Gating:** `RegWrite = (Decoded_RegWrite & CondMet)`. Exception: for `LDI`, `RegWrite` is always asserted, as it is unconditional.
        
    5. [ ] **Branch Logic:** For a `B` instruction, if `CondMet` is true, signal a branch. The branch target offset comes from register `Rs` (specified in `Instr[7:4]`), **not** an immediate.
        
    6. [ ] **Register Address Logic:**
        - Decode source register `Rs` address from `Instr[3:0]`.
        - Decode destination register `Rd` address. This requires a MUX based on opcode: `Rd_Addr = (is_LDI) ? Instr[11:8] : Instr[7:4]`.

    7. [ ] **Immediate & Control Logic for LDI:**
        - The `LDI` instruction `Rd = Rd + (Imm << Shift)` is special.
        - The decoder must extract `Imm[7:4]` and `Shift[3:0]` from the instruction.
        - It must set `ALUOp` to `ADD` and configure `ALUSrc` to use a specially constructed immediate created from `(Imm << Shift)`.
        - It must ensure the old value of `Rd` is routed to the ALU's 'A' input.
        
- **Verification:** Test Conditional Logic. Instruction `ADD EQ` should only assert `RegWrite` if `Z` flag input is 1.
    

### Checkpoint 6: Program Counter Logic

- **Goal:** Manage the Instruction Pointer.
    
- **Files Required:** `pc_unit.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Define `PC` register (16-bit).
        
    2. [ ] **Next PC Logic:** Use `PC_Src` from decoder. `PC_Next = (PC_Src == 'BRANCH') ? (PC + 1 + Branch_Offset_From_Reg) : (PC + 1)`. The offset comes from the register file (`Rs`), not an immediate.
        
    3. [ ] Output `Physical_PC = {CS, PC}`.
        
- **Verification:** Check wrapping (0xFFFF -> 0x0000) and Branching logic.
    

## Phase 3: The Pipeline Construction

**Design Note:** A global, synchronous, active-high `reset` signal must be implemented. On reset, the PC should be set to the boot address, and all pipeline registers must be cleared to insert NOPs, preventing propagation of invalid data.

### Checkpoint 7: Fetch & Decode Stages

- **Goal:** The first two pipeline stages.
    
- **Files Required:** `fetch_stage.sv`, `decode_stage.sv`, `if_id_reg.sv`, `cpu_tb.sv`
    
- **Sub-Tasks:**
    
    1. [ ] **Fetch:** Instantiate `pc_unit`. Create a `case` statement (Mock ROM) returning machine code for 3-4 instructions.
        
    2. [ ] **IF/ID Register:** Simple D-Flip-Flop for `Instr` and `PC`.
        
    3. [ ] **Decode:** Instantiate `decoder` and `reg_file`. Connect `Instr` fields to inputs.
        
    4. [ ] **Top Level:** Wire Fetch -> IF/ID -> Decode.
        
- **Verification:** See an instruction flow from the Mock ROM to the Decoder outputs.
    

### Checkpoint 8: Execute Stage

- **Goal:** Perform calculations and determine memory addresses.
    
- **Files Required:** `execute_stage.sv`, `id_ex_reg.sv` (update), `ex_mem_reg.sv`
    
- **Sub-Tasks:**
    
    1. [ ] **ID/EX Register:** Ensure it passes all necessary control signals, register data, and immediates.
        
    2. [ ] **Execute Stage Logic:** Instantiate the `alu`. Use `ALUSrc` mux to select between register data and immediate value for the second ALU operand.
        
    3. [ ] **EX/MEM Register:** Create the pipeline register to hold `ALUResult`, `WriteData` for stores, destination register address (`Rd`), and control signals for the MEM and WB stages.
        
- **Verification:** In simulation, check that the ALU output in the EX/MEM register is correct for arithmetic instructions.
    

## Phase 4: Memory & Hazards

### Checkpoint 9: Memory & Writeback Stages

- **Goal:** Add data memory access and write results back to the register file.
    
- **Files Required:** `mem_stage.sv`, `ram_internal.sv`, `mem_wb_reg.sv`
    
- **Sub-Tasks:**
    
    1. [ ] **Internal RAM:** Create a simple single-port RAM module (`ram_internal.sv`).
        
    2. [ ] **Memory Stage Logic:** Based on `MemRead` or `MemWrite`, access the internal RAM. The address comes from the `ALUResult` in the EX/MEM register.
        
    3. [ ] **MEM/WB Register:** Create the final pipeline register to pass memory read data, ALU results, and `Rd` to the Writeback stage.
    
    4. [ ] **Writeback Logic:** Add a mux controlled by `MemToReg` to select whether to write data from memory or the ALU result back to the register file. This is combinatorial logic, not a full "stage".
        
- **Verification:** `STR` a value to memory, then `LDR` it back into a different register. Verify both the memory contents and the register file.
    

### Checkpoint 10: Hazard Unit (Stalling)

- **Goal:** Prevent pipeline crashes on dependencies.
    
- **Files Required:** `hazard_unit.sv`
    
- **Sub-Tasks:**
    
    1. [ ] Detect **Data Hazard (Load-Use):** If `ID_EX.MemRead` is true and `ID_EX.Rd` matches a source register in `IF_ID`, stall the pipeline.
        
    2. [ ] Detect **Control Hazard (Branch Taken):** If a branch is taken in the Decode stage, flush the instruction that was incorrectly fetched.
        
    3. [ ] Detect **Structural Hazard (Multi-Cycle):** If `ID_EX.Opcode` is `MUL` or `DIV`, freeze the `IF` and `ID` stages until the `EX` stage signals completion.
        
    4. [ ] **Stall/Flush Logic:** Output signals like `stall_PC`, `stall_IF_ID`, and `flush_IF_ID` to control the pipeline registers.
        
    5. [ ] Connect these signals to the enable/flush inputs of the PC and pipeline registers.
        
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
    
    1. [ ] Design as a **Direct-Mapped** cache.
        
    2. [ ] Create Tag RAM and Data RAM (M9K).
        
    3. [ ] **State Machine:** `IDLE` -> `COMPARE` -> `ALLOCATE` (on miss).
        
    4. [ ] Connect to SDRAM Controller.
        
- **Verification:** Miss causes SDRAM activity. Hit returns in 1 cycle.
    

## Phase 6: System Boot & Integration

### Checkpoint 14: Boot ROM
- **Goal:** Create a small, read-only memory to hold the initial code.
- **Files Required:** `boot_rom.sv`
- **Sub-Tasks:**
    1. [ ] Create a ROM module that is initialized from a hex file (`$readmemh`).
    2. [ ] Write a minimal bootloader in assembly:
        - Initialize the Stack Pointer.
        - Potentially copy a larger program from a known location (e.g., UART, external flash) to SDRAM.
        - Jump to the main program in SDRAM.
    3. [ ] Assemble the bootloader using `phoenix-as` and generate the hex file.
- **Verification:** On reset, the CPU should fetch its first instructions from the Boot ROM.

### Checkpoint 15: Final System Top

- **Goal:** Full FPGA deployment.
    
- **Files Required:** `top.sv`, `ProjectPhoenix.qsf` (Pin assignments)
    
- **Sub-Tasks:**
    
    1. [ ] Instantiate PLL (133MHz).
        
    2. [ ] Connect CPU, Cache, SDRAM Controller, Boot ROM, and UART through the system bus/interconnect.
        
    3. [ ] Map MMIO logic to physical pins (e.g., LEDs, UART TX/RX).
        
    4. [ ] **Timing Constraints:** Set up `.sdc` file for 133MHz.
        
- **Verification:** The bootloader runs from ROM and successfully jumps to a simple LED blinking program loaded into SDRAM.

## Phase 7: Interrupts & Exceptions

### Checkpoint 16: Basic Exception Handling
- **Goal:** Implement a basic mechanism for handling illegal instructions or memory faults.
- **Files Required:** `cpu_top.sv` (update), `exception_logic.sv`
- **Sub-Tasks:**
    1. [ ] Define exception causes (e.g., illegal instruction, misaligned access).
    2. [ ] Add `Cause` and `EPC` (Exception Program Counter) CSRs (Control/Status Registers).
    3. [ ] On exception detection, flush the pipeline and force the PC to a single exception handler address (located in the Boot ROM).
    4. [ ] Implement a simple exception handler routine in the boot ROM that can identify the cause.
- **Verification:** Execute an undefined instruction and verify the PC jumps to the handler address.
