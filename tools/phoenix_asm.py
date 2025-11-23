#!/usr/bin/env python3

"""
Project Phoenix 16-Bit ISA Assembler (V5.0) - Section Support

Updates in V5.0:
- Added support for .text and .data sections.
- Generates separate text.hex and data.hex files.
- Labels now resolve to full 24-bit physical addresses.

Usage:
    python phoenix_asm.py <input.asm>
"""

import sys
import re

# --- ISA Definition ---

TEXT_BASE_ADDR = 0x000000
DATA_BASE_ADDR = 0x010000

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
    text_addr, data_addr = 0, 0
    section = '.text'

    for ln, text in enumerate(lines, 1):
        try:
            lbl, mne, ops = parse_line(text)

            # Process section directives first to correctly scope labels
            if mne and mne.startswith('.'):
                if mne == '.text': section = '.text'
                elif mne == '.data': section = '.data'

            current_word_offset = text_addr if section == '.text' else data_addr
            current_base_addr = TEXT_BASE_ADDR if section == '.text' else DATA_BASE_ADDR
            phys_addr = current_base_addr + current_word_offset * 2

            if lbl:
                if lbl.upper() in symbol_table: raise ValueError(f"Duplicate label: {lbl}")
                symbol_table[lbl.upper()] = phys_addr

            if not mne or mne in ['.text', '.data']: continue

            size = 0
            if mne.startswith('.'):
                if mne == '.word':
                    if section != '.data': raise ValueError(".word directive can only be used in .data section")
                    size = len(ops.split(','))
                elif mne == '.string':
                    if section != '.data': raise ValueError(".string directive can only be used in .data section")
                    s = re.match(r'^"([^"]*)"$', ops).group(1)
                    size = (len(s) + 2) // 2 # Words needed for string + null terminator + padding
            elif section == '.text':
                base, _, _type = parse_mnemonic_cond(mne)
                is_addsub_imm = False
                if base in {'ADD', 'SUB'}:
                    o = [x.strip() for x in ops.split(',')]
                    if len(o) == 2 and not is_register(o[1]): is_addsub_imm = True
                if is_addsub_imm: size = 6
                elif mne.upper() == 'LOAD_ADDR': size = 5
                elif _type == 'B' and not is_register(ops): size = 6
                else: size = 1

            lines_info.append({
                'ln': ln, 'text': text, 'mne': mne, 'ops': ops,
                'sec': section, 'addr': phys_addr, 'label_def': lbl
            })
            if section == '.text': text_addr += size
            else: data_addr += size
        except Exception as e:
            print(f"Pass 1 Error Line {ln}: {e}", file=sys.stderr)
            return None, None
    return symbol_table, lines_info

def pass_two(sym_table, lines_info):
    print("  Starting Pass 2...")
    text_hex, data_hex = [], []
    i = 0
    while i < len(lines_info):
        curr = lines_info[i]
        next_line = lines_info[i+1] if i+1 < len(lines_info) else None
        
        try:
            reordered = False
            if (curr['sec'] == '.text' and next_line and next_line['sec'] == '.text'):
                next_base, next_cond, next_type = parse_mnemonic_cond(next_line['mne'])
                is_pseudo_branch = (next_type == 'B' and not is_register(next_line['ops']))
                if is_pseudo_branch and not next_line['label_def']:
                    curr_base, _, curr_type = parse_mnemonic_cond(curr['mne'])
                    uses_r12 = 'R12' in curr['ops'].upper()
                    is_flag_setter = curr_base in FLAG_SETTERS
                    is_addsub_imm_reorder_check = False
                    if curr_base in {'ADD', 'SUB'}:
                        o = [x.strip() for x in curr['ops'].split(',')]
                        if len(o) == 2 and not is_register(o[1]): is_addsub_imm_reorder_check = True
                    
                    if is_flag_setter and not uses_r12 and not is_addsub_imm_reorder_check:
                        print(f"    [Info] Reordering instructions at line {curr['ln']} to preserve flags.")
                        target_label = next_line['ops'].lstrip('.')
                        if target_label.upper() not in sym_table: raise ValueError(f"Missing label: {target_label}")
                        target_addr = sym_table[target_label.upper()]
                        
                        branch_op_addr = curr['addr'] + 12
                        setup_code = build_pseudo_setup_r12(target_addr, branch_op_addr)
                        for c in setup_code: text_hex.append(f"0x{c:04X}")
                        
                        alu_words = []
                        cb, c_cond, _ = parse_mnemonic_cond(curr['mne'])
                        c_cond_val = CONDITIONS[c_cond]
                        if curr_type == 'R': alu_words = build_r_type(OPCODES[cb][0], c_cond_val, curr['ops'], cb)
                        elif curr_type == 'I': alu_words = build_i_type(OPCODES[cb][0], c_cond_val, curr['ops'], cb)
                        for c in alu_words: text_hex.append(f"0x{c:04X}")
                        
                        n_cond_val = CONDITIONS[next_cond] if next_cond else 0
                        branch_word = (OPCODES['B'][0] << 12) | (n_cond_val << 8) | (ASSEMBLER_TEMP_REG << 4) | 0
                        text_hex.append(f"0x{branch_word:04X}")
                        
                        i += 2
                        reordered = True
                        
            if not reordered:
                if curr['sec'] == '.text':
                    base, cond, type = parse_mnemonic_cond(curr['mne'])
                    op_val, cond_val = 0, 0
                    if base in OPCODES:
                        op_val = OPCODES[base][0]
                        cond_val = CONDITIONS[cond] if cond else 0
                        
                    words = []
                    is_addsub_imm = False
                    if base in {'ADD', 'SUB'}:
                        o = [x.strip() for x in curr['ops'].split(',')]
                        if len(o) == 2 and not is_register(o[1]): is_addsub_imm = True
                        
                    if is_addsub_imm:
                        rd_str, imm_str = [x.strip() for x in curr['ops'].split(',')]
                        rd, imm_val = parse_register(rd_str), parse_immediate(imm_str, 16, True, sym_table)
                        temp_reg = ASSEMBLER_TEMP_REG
                        load_imm_words = [(OPCODES['CPY'][0]<<12)|(CONDITIONS['AL']<<8)|(temp_reg<<4)|0]
                        ldi, temp_rd = OPCODES['LDI'][0] << 12, temp_reg << 8
                        load_imm_words.append(ldi | temp_rd | ((imm_val>>12 & 0xF)<<4) | 0xC)
                        load_imm_words.append(ldi | temp_rd | ((imm_val>>8 & 0xF)<<4) | 0x8)
                        load_imm_words.append(ldi | temp_rd | ((imm_val>>4 & 0xF)<<4) | 0x4)
                        load_imm_words.append(ldi | temp_rd | ((imm_val & 0xF)<<4) | 0x0)
                        op_word = (op_val << 12) | (cond_val << 8) | (rd << 4) | temp_reg
                        words = load_imm_words + [op_word]
                    elif type == 'R': words = build_r_type(op_val, cond_val, curr['ops'], base)
                    elif type == 'I': words = build_i_type(op_val, cond_val, curr['ops'], base)
                    elif type == 'L': words = build_l_type(op_val, curr['ops'])
                    elif type == 'C': words = [0]
                    elif type == 'B':
                        if is_register(curr['ops']): words = build_b_register(op_val, cond_val, curr['ops'])
                        else:
                            t_lbl = curr['ops'].lstrip('.')
                            if t_lbl.upper() not in sym_table: raise ValueError(f"Missing: {t_lbl}")
                            branch_op_addr = curr['addr'] + 10
                            setup = build_pseudo_setup_r12(sym_table[t_lbl.upper()], branch_op_addr)
                            words = setup + [(op_val << 12) | (cond_val << 8) | (ASSEMBLER_TEMP_REG << 4) | 0]
                    elif type == 'PSEUDO': words = build_pseudo_load_addr(curr['ops'], sym_table)
                    for w in words: text_hex.append(f"0x{w:04X}")
                
                elif curr['sec'] == '.data':
                    if curr['mne'] == '.word':
                        for v in [x.strip() for x in curr['ops'].split(',')]:
                            data_hex.append(f"0x{parse_immediate(v, 16, True, sym_table):04X}")
                    elif curr['mne'] == '.string':
                        s = re.match(r'^"([^"]*)"$', curr['ops']).group(1)
                        b = list(s.encode('ascii')) + [0]
                        if len(b)%2: b.append(0)
                        for k in range(0, len(b), 2):
                            data_hex.append(f"0x{(b[k+1]<<8)|b[k]:04X}") # Little Endian word packing
                i += 1
        except Exception as e:
            print(f"Pass 2 Error Line {curr['ln']}: {e}", file=sys.stderr)
            return None, None
            
    return text_hex, data_hex

def main():
    if len(sys.argv) != 2:
        print("Usage: python3 phoenix_asm.py <in.asm>")
        sys.exit(1)

    in_file = sys.argv[1]
    text_file, data_file = "text.hex", "data.hex"

    with open(in_file, 'r') as f: lines = f.readlines()
    sym, info = pass_one(lines)
    if not sym: sys.exit(1)

    text_hex, data_hex = pass_two(sym, info)
    if text_hex is None: sys.exit(1)

    with open(text_file, 'w') as f:
        for h in text_hex: f.write(h[2:] + '\n')
    print(f"Success. {len(text_hex)} words written to {text_file}.")

    with open(data_file, 'w') as f:
        for h in data_hex: f.write(h[2:] + '\n')
    print(f"Success. {len(data_hex)} words written to {data_file}.")

if __name__ == "__main__":
    main()
