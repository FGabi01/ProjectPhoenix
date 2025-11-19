# Project Phoenix: TODO List

## Phase 0: Architecture & Tooling
- [ ] Define System Architecture & create Assembler.

## Phase 1: The Math Engine
- [ ] Implement `alu.sv` (ADD, SUB, AND, OR, XOR, INV, Flags).
- [ ] Add `SHL` and `SHR` logic to `alu.sv`.
- [ ] Create `reg_file.sv` (16x16) using Logic Elements (Flip-Flops).
- [ ] Create `segment_regs.sv` (CS/DS) with MMIO write logic.

## Phase 2: Control Logic
- [ ] Implement `decoder.sv` (Opcode -> Control Signals).
- [ ] Create `pc_unit.sv` (Increment & Branch logic).

## Phase 3: Pipeline Construction
- [ ] Build Fetch & Decode stages with `if_id` pipeline register.
- [ ] Build Execute stage with `id_ex` & `ex_mem` registers.

## Phase 4: Hazards & Memory
- [ ] Add Memory stage (`mem_stage.sv`) and Writeback logic.
- [ ] Implement `hazard_unit.sv` to stall on Load-Use hazards.
- [ ] Implement `forwarding_unit.sv` to bypass ALU results.

## Phase 5: External World
- [ ] Implement `sdram_controller.sv` state machine (Init, Read, Write).
- [ ] Create `l1_cache.sv` (Direct Mapped) and connect to SDRAM.

## Phase 6: System Boot & Integration
- [ ] Create `boot_rom.sv` with a basic bootloader.
- [ ] Integrate all components in `top.sv` with pin assignments.

## Phase 7: Interrupts & Exceptions
- [ ] Implement basic exception handling for illegal opcodes.
