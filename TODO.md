# Project Phoenix: TODO List

## Phase 0: Architecture & Tooling
- [X] Define System Architecture & create Assembler.

## Phase 1: The Math Engine
- [X] Implement `alu.sv` & `tb_alu.sv` (ADD, SUB, Logic, Flags).
- [ ] Add `SHL` and `SHR` logic and test vectors to ALU.
- [ ] Create `reg_file.sv` & `tb_reg_file.sv`.
- [ ] Create `segment_regs.sv` & `tb_segment_regs.sv`.

## Phase 2: Control Logic
- [ ] Implement `decoder.sv` & `tb_decoder.sv`.
- [ ] Create `pc_unit.sv` & `tb_pc_unit.sv`.

## Phase 3: Pipeline Construction
- [ ] Build Fetch & Decode stages with `if_id` register.
- [ ] Build Execute stage with `id_ex` & `ex_mem` registers.
- [ ] Create `cpu_tb.sv` for pipeline integration testing.

## Phase 4: Hazards & Memory
- [ ] Add `ram_internal.sv` and `mem_stage.sv` & test with `cpu_tb.sv`.
- [ ] Implement `hazard_unit.sv` & verify with `cpu_tb.sv`.
- [ ] Implement `forwarding_unit.sv` & verify with `cpu_tb.sv`.

## Phase 5: External World
- [ ] Implement `sdram_controller.sv` & `tb_sdram.sv`.
- [ ] Create `l1_cache.sv` & `tb_cache.sv`.

## Phase 6: System Boot & Integration
- [ ] Create `boot_rom.sv` & `tb_boot_rom.sv`.
- [ ] Integrate all components in `top.sv` for synthesis.

## Phase 7: Interrupts & Exceptions
- [ ] Implement exception logic & verify with `cpu_tb.sv`.
