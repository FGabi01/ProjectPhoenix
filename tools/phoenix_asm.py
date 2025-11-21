#!/usr/bin/env python3

"""
Project Phoenix 16-Bit ISA Assembler (V4) - Safe Branching

Updates in V4:
- Automatic Instruction Reordering:
  If a Flag-Setting ALU instruction (e.g., SUB) is immediately followed by a 
  Pseudo-Branch (e.g., BGE loop), the assembler swaps the order of the 
  'R12 Setup' and the 'ALU instruction'.
  
  Order becomes: [Setup R12] -> [SUB] -> [BGE R12]
  This ensures the flags set by SUB are not clobbered by the R12 setup.

Usage:
    python phoenix_asm_v4.py <input.asm> <output.hex>
"""

import sys
import re

# --- ISA Definition ---

REGISTERS = {
    'R0': 0, 'R1': 1, 'R2': 2, 'R3': 3,
    'R4': 4, 'R5': 5, 'R6': 6, 'R7': 7,
    'R8': 8, 'R9': 9, 'R10': 10, 'R11': 11,
    'R12': 12, 'R13': 13, 'R14': 14, 'R15': 15,
    'SP': 13, 'LR': 14, 'PC': 15
}

ASSEMBLER_TEMP_REG = 12 

OPCODES = {
    'HLT': (0b0000, 'C'), 'CPY': (0b0001, 'R'), 'LDR': (0b0010, 'R'),
    'STR': (0b0011, 'R'), 'ADD': (0b0100, 'R'), 'SUB': (0b0101, 'R'),
    'MUL': (0b0110, 'R'), 'DIV': (0b0111, 'R'), 'AND': (0b1000, 'R'),
    'OR':  (0b1001, 'R'), 'XOR': (0b1010, 'R'), 'INV': (0b1011, 'R'),
    'SHR': (0b1100, 'I'), 'SHL': (0b1101, 'I'), 'B':   (0b1110, 'B'),
    'LDI': (0b1111, 'L'),
}

# Instructions that set flags (Candidates for reordering)
FLAG_SETTERS = {'ADD', 'SUB', 'MUL', 'DIV', 'AND', 'OR', 'XOR', 'INV'}

CONDITIONS = {
    'EQ': 0b0000, 'NE': 0b0001, 'GE': 0b0010, 'GT': 0b0011,
    'LE': 0b0100, 'LT': 0b0101, 'AL': 0b1110, 'NV': 0b1111
}

# --- Helper Functions ---

def is_register(op_str):
    return op_str.strip().upper() in REGISTERS

def parse_register(reg_str, allow_r15=False):
    reg = reg_str.strip().upper()
    if reg not in REGISTERS:
        raise ValueError(f"Invalid register '{reg_str}'.")
    val = REGISTERS[reg]
    if val == 15 and not allow_r15:
        raise ValueError(f"Invalid use of R15/PC. Only B (Branch) can use R15.")
    return val

def parse_immediate(imm_str, bits=4, allow_labels=False, symbol_table=None):
    imm_str = imm_str.strip()
    clean_imm_str = imm_str.lstrip('.') # Handle .label syntax

    if allow_labels and symbol_table and clean_imm_str.upper() in symbol_table:
        return symbol_table[clean_imm_str.upper()]
        
    try:
        if imm_str.lower().startswith('0x'): val = int(imm_str, 16)
        else: val = int(imm_str, 10)
    except ValueError:
        raise ValueError(f"Invalid immediate value '{imm_str}'.")
    
    max_val = (1 << bits) - 1
    if bits == 16:
        min_val = -(1 << 15)
        if val < min_val or val > (1<<16)-1:
             raise ValueError(f"Value '{imm_str}' out of 16-bit range.")
        return val & 0xFFFF 
    else:
        if not (0 <= val <= max_val):
            raise ValueError(f"Immediate '{imm_str}' out of 4-bit range.")
        return val

def parse_line(line):
    label, mnemonic, operands = None, None, None
    if ';' in line: line = line[:line.find(';')]
    line = line.strip()
    if not line: return None, None, None

    if ':' in line:
        parts = line.split(':', 1)
        label = parts[0].strip()
        line = parts[1].strip()

    if not line: return label, None, None
        
    parts = line.split(maxsplit=1)
    mnemonic = parts[0]
    operands = parts[1].strip() if len(parts) > 1 else ""
    return label, mnemonic, operands

def parse_mnemonic_cond(mnemonic_str):
    mnemonic_str = mnemonic_str.upper()
    if mnemonic_str in ['HLT', 'LDI']: return (mnemonic_str, None, OPCODES[mnemonic_str][1])
    if mnemonic_str == 'LOAD_ADDR': return ('LOAD_ADDR', None, 'PSEUDO')

    cond_str = 'AL'
    base_op_str = mnemonic_str
    if len(mnemonic_str) > 2 and mnemonic_str[-2:] in CONDITIONS:
        cond_str = mnemonic_str[-2:]
        base_op_str = mnemonic_str[:-2]

    if base_op_str not in OPCODES:
        raise ValueError(f"Unknown instruction '{base_op_str}'")
    return (base_op_str, cond_str, OPCODES[base_op_str][1])

# --- Builders ---

def build_r_type(op, cond, ops, base):
    o = [x.strip() for x in ops.replace('[','').replace(']','').split(',') if x]
    if base == 'INV': rd, rs = parse_register(o[0]), 0
    elif base == 'LDR': rd, rs = parse_register(o[0]), parse_register(o[1])
    elif base == 'STR': rs, rd = parse_register(o[0]), parse_register(o[1])
    else: rd, rs = parse_register(o[0]), parse_register(o[1])
    return [(op << 12) | (cond << 8) | (rd << 4) | rs]

def build_i_type(op, cond, ops, base):
    o = [x.strip() for x in ops.split(',')]
    return [(op << 12) | (cond << 8) | (parse_register(o[0]) << 4) | parse_immediate(o[1], 4)]

def build_l_type(op, ops):
    o = [x.strip() for x in ops.split(',')]
    return [(op << 12) | (parse_register(o[0]) << 8) | (parse_immediate(o[1], 4) << 4) | parse_immediate(o[2], 4)]

def build_b_register(op, cond, ops):
    return [(op << 12) | (cond << 8) | (parse_register(ops, True) << 4) | 0]

def build_pseudo_setup_r12(target_addr, branch_instr_addr):
    """Generates the 5 instructions to load R12 with the offset."""
    # Offset = Target - (Branch_Instr_Addr + 1 + Rs) => Rs = Target - Branch_Instr_Addr - 1
    # Wait, PC = PC + 1 + Rs. The PC at execution is Branch_Instr_Addr.
    # Next PC is Branch_Instr_Addr + 1.
    # Jump Target = (Branch_Instr_Addr + 1) + Rs.
    # So Rs = Target - (Branch_Instr_Addr + 1).
    
    offset = target_addr - (branch_instr_addr + 2)
    offset_u16 = offset & 0xFFFF
    
    codes = []
    # CPY R12, R0
    codes.append((OPCODES['CPY'][0] << 12) | (CONDITIONS['AL'] << 8) | (ASSEMBLER_TEMP_REG << 4) | 0)
    # LDI Sequence
    ldi = OPCODES['LDI'][0] << 12
    rd = ASSEMBLER_TEMP_REG << 8
    codes.append(ldi | rd | ((offset_u16 >> 12 & 0xF) << 4) | 0xC)
    codes.append(ldi | rd | ((offset_u16 >> 8 & 0xF) << 4) | 0x8)
    codes.append(ldi | rd | ((offset_u16 >> 4 & 0xF) << 4) | 0x4)
    codes.append(ldi | rd | ((offset_u16 >> 0 & 0xF) << 4) | 0x0)
    return codes

def build_pseudo_load_addr(ops, sym_table):
    o = [x.strip() for x in ops.split(',')]
    rd, label = parse_register(o[0]), o[1].lstrip('.')
    if label.upper() not in sym_table: raise ValueError(f"Undefined: {label}")
    addr = sym_table[label.upper()]
    
    res = [(OPCODES['CPY'][0]<<12)|(CONDITIONS['AL']<<8)|(rd<<4)|0]
    ldi = OPCODES['LDI'][0] << 12
    res.append(ldi | (rd<<8) | ((addr>>12 & 0xF)<<4) | 0xC)
    res.append(ldi | (rd<<8) | ((addr>>8 & 0xF)<<4) | 0x8)
    res.append(ldi | (rd<<8) | ((addr>>4 & 0xF)<<4) | 0x4)
    res.append(ldi | (rd<<8) | ((addr & 0xF)<<4) | 0x0)
    return res

# --- Passes ---

def pass_one(lines):
    print("  Starting Pass 1...")
    symbol_table = {}
    lines_info = []
    addr = 0
    section = '.text'
    
    for ln, text in enumerate(lines, 1):
        try:
            lbl, mne, ops = parse_line(text)
            if lbl: 
                if lbl.upper() in symbol_table: raise ValueError(f"Duplicate label: {lbl}")
                symbol_table[lbl.upper()] = addr
            
            if not mne: continue
            
            size = 0
            if mne.startswith('.'):
                if mne == '.text': section = '.text'
                elif mne == '.data': section = '.data'
                elif mne == '.word': 
                    if section != '.data': raise ValueError(".word in .text")
                    size = len(ops.split(','))
                elif mne == '.string':
                    if section != '.data': raise ValueError(".string in .text")
                    s = re.match(r'^"([^"]*)"$', ops).group(1)
                    size = (len(s) + 2 + (len(s)%2)) // 2
            elif section == '.text':
                base, _, type = parse_mnemonic_cond(mne)
                if mne.upper() == 'LOAD_ADDR': size = 5
                elif type == 'B' and not is_register(ops): size = 6 # Pseudo-branch
                else: size = 1
            
            lines_info.append({
                'ln': ln, 'text': text, 'mne': mne, 'ops': ops, 
                'sec': section, 'addr': addr, 'label_def': lbl
            })
            addr += size
        except Exception as e:
            print(f"Pass 1 Error Line {ln}: {e}", file=sys.stderr)
            return None, None
    return symbol_table, lines_info

def pass_two(sym_table, lines_info):
    print("  Starting Pass 2...")
    hex_out = []
    i = 0
    while i < len(lines_info):
        curr = lines_info[i]
        next_line = lines_info[i+1] if i+1 < len(lines_info) else None
        
        try:
            # --- Optimization Check: Reorder ALU -> Branch ---
            reordered = False
            if (curr['sec'] == '.text' and next_line and next_line['sec'] == '.text'):
                
                # Check Next Line (Must be Pseudo Branch with NO label)
                next_base, next_cond, next_type = parse_mnemonic_cond(next_line['mne'])
                is_pseudo_branch = (next_type == 'B' and not is_register(next_line['ops']))
                
                if is_pseudo_branch and not next_line['label_def']:
                    # Check Current Line (Must be Flag Setter and NOT use R12)
                    curr_base, _, curr_type = parse_mnemonic_cond(curr['mne'])
                    
                    uses_r12 = 'R12' in curr['ops'].upper()
                    is_flag_setter = curr_base in FLAG_SETTERS
                    
                    if is_flag_setter and not uses_r12:
                        print(f"    [Info] Reordering instructions at line {curr['ln']} to preserve flags.")
                        
                        # 1. Generate Setup Code for Branch (injected first)
                        # The branch op will eventually end up at: curr['addr'] + 6
                        # Wait! Original: ALU (addr), Branch (addr+1). Branch Op is at (addr+1)+5 = addr+6.
                        # New: Setup (addr), ALU (addr+5), Branch Op (addr+6).
                        # The Branch Op address is IDENTICAL.
                        
                        target_label = next_line['ops'].lstrip('.')
                        if target_label.upper() not in sym_table: raise ValueError(f"Missing label: {target_label}")
                        target_addr = sym_table[target_label.upper()]
                        branch_op_addr = curr['addr'] + 6 # Address where the 'B' instruction sits
                        
                        setup_code = build_pseudo_setup_r12(target_addr, branch_op_addr)
                        for c in setup_code: hex_out.append(f"0x{c:04X}")
                        
                        # 2. Generate ALU Code (executed second)
                        alu_words = build_r_type(OPCODES[curr_base][0], CONDITIONS[_], curr['ops'], curr_base)
                        # Note: we need to re-parse cond from curr['mne'] properly
                        cb, c_cond, _ = parse_mnemonic_cond(curr['mne'])
                        c_cond_val = CONDITIONS[c_cond]
                        if curr_type == 'R':
                            alu_words = build_r_type(OPCODES[cb][0], c_cond_val, curr['ops'], cb)
                        # (Assuming only R-types set flags for now, add I-type if needed)
                        
                        for c in alu_words: hex_out.append(f"0x{c:04X}")
                        
                        # 3. Generate Branch Op (executed last)
                        n_cond_val = CONDITIONS[next_cond] if next_cond else 0
                        branch_word = (OPCODES['B'][0] << 12) | (n_cond_val << 8) | (ASSEMBLER_TEMP_REG << 4) | 0
                        hex_out.append(f"0x{branch_word:04X}")
                        
                        i += 2 # Skip next line
                        reordered = True

            if not reordered:
                # Standard Generation
                if curr['sec'] == '.text' and not curr['mne'].startswith('.'):
                    base, cond, type = parse_mnemonic_cond(curr['mne'])
                    op_val = OPCODES[base][0]
                    cond_val = CONDITIONS[cond] if cond else 0
                    words = []
                    
                    if type == 'R': words = build_r_type(op_val, cond_val, curr['ops'], base)
                    elif type == 'I': words = build_i_type(op_val, cond_val, curr['ops'], base)
                    elif type == 'L': words = build_l_type(op_val, curr['ops'])
                    elif type == 'C': words = [0]
                    elif type == 'B':
                        if is_register(curr['ops']): words = build_b_register(op_val, cond_val, curr['ops'])
                        else:
                            # Normal Pseudo Branch (No reordering)
                            t_lbl = curr['ops'].lstrip('.')
                            if t_lbl.upper() not in sym_table: raise ValueError(f"Missing: {t_lbl}")
                            # Address of B instruction is curr['addr'] + 5
                            setup = build_pseudo_setup_r12(sym_table[t_lbl.upper()], curr['addr'] + 5)
                            words = setup + [(op_val << 12) | (cond_val << 8) | (ASSEMBLER_TEMP_REG << 4) | 0]
                    elif type == 'PSEUDO': words = build_pseudo_load_addr(curr['ops'], sym_table)
                    
                    for w in words: hex_out.append(f"0x{w:04X}")

                elif curr['sec'] == '.data':
                    if curr['mne'] == '.word':
                        for v in [x.strip() for x in curr['ops'].split(',')]:
                            hex_out.append(f"0x{parse_immediate(v, 16, True, sym_table):04X}")
                    elif curr['mne'] == '.string':
                        s = re.match(r'^"([^"]*)"$', curr['ops']).group(1)
                        b = list(s.encode('ascii')) + [0]
                        if len(b)%2: b.append(0)
                        for k in range(0, len(b), 2):
                            hex_out.append(f"0x{(b[k]<<8)|b[k+1]:04X}")
                i += 1

        except Exception as e:
            print(f"Pass 2 Error Line {curr['ln']}: {e}", file=sys.stderr)
            return None
            
    return hex_out

def main():
    if len(sys.argv) != 3:
        print("Usage: python3 phoenix_asm_v4.py <in.asm> <out.hex>")
        sys.exit(1)
    with open(sys.argv[1],'r') as f: lines = f.readlines()
    sym, info = pass_one(lines)
    if not sym: sys.exit(1)
    hex_c = pass_two(sym, info)
    if not hex_c: sys.exit(1)
    with open(sys.argv[2],'w') as f:
        for h in hex_c: f.write(h[2:] + '\n')
    print(f"Success. {len(hex_c)} words written.")

if __name__ == "__main__":
    main()
