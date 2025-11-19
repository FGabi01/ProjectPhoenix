# Project Phoenix V3: Execution Checklist

## Architecture Definition (Prerequisites)
- [ ] **Checkpoint 0:** Define ISA and System Memory Map.

## Phase 1: The Math Engine

- [ ] **Checkpoint 1:** Implement `alu.sv` (ADD, SUB, AND, OR, XOR, INV, Flags).
    
- [ ] **Checkpoint 2:** Add `SHL` and `SHR` logic to `alu.sv`.
    
- [ ] **Checkpoint 3:** Create `reg_file.sv` (16x16) using Logic Elements (Flip-Flops).
    
- [ ] **Checkpoint 4:** Create `segment_regs.sv` (CS/DS) with MMIO write logic.
    

## Phase 2: Control Logic

- [ ] **Checkpoint 5:** Implement `decoder.sv` (Opcode -> Control Signals).
    
- [ ] **Checkpoint 6:** Create `pc_unit.sv` (Increment & Branch logic).
    

## Phase 3: Pipeline Construction

- [ ] **Checkpoint 7:** Build Fetch & Decode stages with `if_id` pipeline register.
    
- [ ] **Checkpoint 8:** Build Execute & Writeback stages with `id_ex` & `ex_wb` registers.
    

## Phase 4: Hazards & Memory

- [ ] **Checkpoint 9:** Add `mem_stage.sv` using a temporary M9K Block RAM.
    
- [ ] **Checkpoint 10:** Implement `hazard_unit.sv` to stall on Load-Use hazards.
    
- [ ] **Checkpoint 11:** Implement `forwarding_unit.sv` to bypass ALU results.
    

## Phase 5: External World

- [ ] **Checkpoint 12:** Implement `sdram_controller.sv` state machine (Init, Read, Write).
    
- [ ] **Checkpoint 13:** Create `l1_cache.sv` (Direct Mapped) and connect to SDRAM.
    
- [ ] **Checkpoint 14:** Integrate PLL, CPU, Cache, and UART into `top.sv`.

## Phase 6: Interrupts & Exceptions
- [ ] **Checkpoint 15:** Implement basic exception handling for illegal opcodes.
