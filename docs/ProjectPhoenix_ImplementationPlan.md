# Project Phoenix V3: Agile Implementation Plan

**Strategy:** "Inside-Out." We build the core mathematical units first (just math), then add a brain (decoder), then a body (pipeline), and finally the world (SDRAM).

**How to use this list:** Do not look ahead. Focus _only_ on the current box. If a test fails, stop.

## Phase 1: The "Math Engine" (Combinatorial Logic)

_Goal: Build the components that process data. No clocks, no pipeline, just inputs and outputs._

### ☑ Checkpoint 1: Basic ALU (Arithmetic)

- **Task:** Create `alu.sv`. Implement only `ADD`, `SUB`, `AND`, `OR`, `XOR`, `INV`.
    
- **Input:** `A[15:0]`, `B[15:0]`, `Op[3:0]`
    
- **Output:** `Result[15:0]`, `N`, `Z`, `C`, `V`.
    
- **Test Strategy:**
    
    - [ ] **Test 1 (Add):** Set A=1, B=1, Op=ADD. Verify Result=2.
        
    - [ ] **Test 2 (Overflow):** Set A=0x7FFF, B=1, Op=ADD. Verify Result=0x8000, V=1, N=1.
        
    - [ ] **Test 3 (Zero):** Set A=5, B=5, Op=SUB. Verify Result=0, Z=1.
        

### ☑ Checkpoint 2: The Shifter

- **Task:** Add `SHL` and `SHR` to the `alu.sv` module.
    
- **Note:** Use Verilog `<<` and `>>` operators for now.
    
- **Test Strategy:**
    
    - [ ] **Test 1:** Set A=0xF00F, B=4, Op=SHR. Verify Result=0x0F00.
        
    - [ ] **Test 2:** Set A=0x0001, B=15, Op=SHL. Verify Result=0x8000.
        

### ☑ Checkpoint 3: The Register File

- **Task:** Create `reg_file.sv` (16x16-bit).
    
- **Constraint:** Use **Logic Elements** (Flip-Flops), NOT Block RAM.
    
- **Ports:** `clk`, `we`, `w_addr`, `w_data`, `r_addr_a`, `r_addr_b`, `r_data_a`, `r_data_b`.
    
- **Test Strategy:**
    
    - [ ] **Test 1:** Reset. Verify all registers are 0.
        
    - [ ] **Test 2:** Write 0xDEAD to R1.
        
    - [ ] **Test 3:** In the _same cycle_, read R1 on Port A. Verify you see 0xDEAD (if asynchronous read).
        
    - [ ] **Test 4:** Verify writing to R0 changes nothing (Result is always 0).
        

### ☑ Checkpoint 4: Segment Registers

- **Task:** Create `segment_regs.sv` containing two 8-bit registers: `CS` and `DS`.
    
- **Test Strategy:**
    
    - [ ] **Test 1:** Write 0xFF to CS. Verify Output CS = 0xFF.
        
    - [ ] **Test 2:** Reset. Verify CS=0, DS=0.
        

## Phase 2: The Control Logic

_Goal: Turn 16-bit binary numbers into signals._

### ☑ Checkpoint 5: The Decoder

- **Task:** Create `decoder.sv`.
    
- **Input:** `Instr[15:0]`, `Flags[3:0]`.
    
- **Output:** `ALUControl`, `RegWrite`, `MemWrite`, `MemRead`, `Branch`, `Imm[15:0]`.
    
- **Logic:**
    
    1. Split Instruction: `Opcode = Instr[15:12]`.
        
    2. Decode Condition Code: `Cond = Instr[11:8]`. Combine with Flags to generate `Exec_Enable`.
        
    3. Sign Extend Immediate values for Branching.
        
- **Test Strategy:**
    
    - [ ] **Test 1:** Input `0x4012` (ADD R1, R2). Verify `ALUControl`=ADD, `RegWrite`=1.
        
    - [ ] **Test 2:** Input `0x4112` (ADDNE). Set Z=1. Verify `RegWrite`=0 (Condition fail).
        

### ☑ Checkpoint 6: Program Counter Logic

- **Task:** Create `pc_unit.sv`.
    
- **Logic:** `NextPC = (Branch_Taken) ? (PC + 1 + Offset) : (PC + 1)`.
    
- **Output:** `Physical_PC = {CS, PC}`.
    
- **Test Strategy:**
    
    - [ ] **Test 1:** Verify PC increments by 1 every clock.
        
    - [ ] **Test 2:** Assert `Branch` and `Offset=5`. Verify PC jumps from 10 to 16.
        

## Phase 3: The Pipeline Construction

_Goal: Connect the blocks. This is the "First Boot" of the CPU._

### ☑ Checkpoint 7: Fetch & Decode Stages

- **Task:** Create `fetch_stage.sv` and `decode_stage.sv`.
    
- **Mock ROM:** Inside Fetch, implement a hardcoded `case(PC)` statement:
    
    - `0: LDI R1, 5`
        
    - `1: LDI R2, 3`
        
    - `2: ADD R3, R1, R2`
        
- **Test Strategy:**
    
    - [ ] **Test:** Run simulation. Verify that `fetch_stage` outputs the correct instruction hex codes for cycles 0, 1, 2.
        

### ☑ Checkpoint 8: Execute & Writeback Stages

- **Task:** Instantiate `alu` and `reg_file`. Connect Pipeline Registers `IF_ID`, `ID_EX`, `EX_WB`.
    
- **Test Strategy:**
    
    - [ ] **Test:** Run the Mock ROM program.
        
    - [ ] **Verify:** After Cycle 5, `reg_file` R3 contains 8.
        

## Phase 4: Memory & Hazards

_Goal: Stop the pipeline from crashing._

### ☑ Checkpoint 9: Internal Memory (LDR/STR)

- **Task:** Create `mem_stage.sv` with a 4KB FPGA Block RAM (M9K).
    
- **Logic:** Maps `LDR`/`STR` to this RAM.
    
- **Test Strategy:**
    
    - [ ] **Test:** Program: `STR R1, [R2]` then `LDR R3, [R2]`.
        
    - [ ] **Verify:** R3 ends up with the value of R1.
        

### ☑ Checkpoint 10: Hazard Unit (Stalling)

- **Task:** Detect Load-Use Hazards.
    
- **Scenario:** `LDR R1, [Addr]` followed by `ADD R2, R1`.
    
- **Action:** If detected, force `stall_IF` and `stall_ID` high for 1 cycle.
    
- **Test Strategy:**
    
    - [ ] **Test:** Run the scenario. Verify PC stays constant for 2 cycles.
        

### ☑ Checkpoint 11: Forwarding Unit (Speed)

- **Task:** Detect RAW (Read After Write) hazards.
    
- **Action:** If `EX` needs data that is currently in `MEM` or `WB`, mux it directly to ALU input.
    
- **Test Strategy:**
    
    - [ ] **Test:** `ADD R1, R2, R3` followed by `ADD R4, R1, R5`.
        
    - [ ] **Verify:** Pipeline runs at full speed (1 CPI) with correct result.
        

## Phase 5: The External World

_Goal: The Final Integration._

### ☑ Checkpoint 12: SDRAM Controller State Machine

- **Task:** Implement the Initialization and Read/Write sequences for the HY57V641620.
    
- **Test Strategy:**
    
    - [ ] **Test:** Simulation only. Verify it navigates Init -> Idle -> Activate -> Write.
        

### ☑ Checkpoint 13: The Cache

- **Task:** Implement Direct Mapped L1 Cache.
    
- **Test Strategy:**
    
    - [ ] **Test:** Read Address X (Miss). Verify SDRAM read occurs.
        
    - [ ] **Test:** Read Address X again (Hit). Verify 1 cycle return.
        

### ☑ Checkpoint 14: Final System Top

- **Task:** Connect PLL + CPU + Cache + SDRAM + UART.
    
- **Test:** Blink an LED using code loaded via UART.