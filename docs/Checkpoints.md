# Project Phoenix V3: Execution Checklist

## Architecture Definition (Prerequisites)
- [X] **Checkpoint 0:** Define System Architecture & create Assembler.

## Phase 1: The Math Engine

- [X] **Checkpoint 1:** Implement `alu.sv` (ADD, SUB, AND, OR, XOR, INV, Flags).
    
- [X] **Checkpoint 2:** Add `SHL` and `SHR` logic to `alu.sv`.
    
- [X] **Checkpoint 3:** Create `reg_file.sv` (16x16) using Logic Elements (Flip-Flops).
    
- [X] **Checkpoint 4:** Create `segment_regs.sv` (CS/DS) with MMIO write logic.
    

## Phase 2: Control Logic

- [X] **Checkpoint 5:** Implement `decoder.sv` (Opcode -> Control Signals).
    
- [X] **Checkpoint 6:** Create `pc_unit.sv` (Increment & Branch logic).
    

## Phase 3: Pipeline Construction

- [X] **Checkpoint 7:** Build Fetch & Decode stages with `if_id` pipeline register.
    
- [X] **Checkpoint 8:** Build Execute stage with `id_ex` & `ex_mem` registers.
    

## Phase 4: Hazards & Memory

- [X] **Checkpoint 9:** Add Memory stage (`mem_stage.sv`) and Writeback logic.
    
- [X] **Checkpoint 10:** Implement `hazard_unit.sv` to stall on Load-Use hazards.
    
- [X] **Checkpoint 11:** Implement `forwarding_unit.sv` to bypass ALU results.
    

## Phase 5: External World

- [ ] **Checkpoint 12:** Implement `sdram_controller.sv` state machine (Init, Read, Write).
    
- [ ] **Checkpoint 13:** Create `l1_cache.sv` (Direct Mapped) and connect to SDRAM.
    

## Phase 6: System Boot & Integration
- [ ] **Checkpoint 14:** Create `boot_rom.sv` with a basic bootloader.
- [ ] **Checkpoint 15:** Integrate all components in `top.sv` with pin assignments.

## Phase 7: Interrupts & Exceptions
- [ ] **Checkpoint 16:** Implement basic exception handling for illegal opcodes.
