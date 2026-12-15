#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把 test/*.asm 汇编并生成可综合的 imem.v / dmem.v。

用法（在工程根目录）：
    python tools/gen_mem.py test/prog1.asm
    python tools/gen_mem.py test/prog2.asm --words 64

注意：
  * 默认 64 字，10M08 上资源比较宽松；128 字也能 fit（约 75% LE）。
  * 这是组合读存储器，必须用 initial 写初值；不要换成 M9K 同步读，
    否则单周期取指/读数据会多一拍。
  * 程序长度和数据长度不能超过 --words。
"""

import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def read_hex(path: Path, words: int):
    lines = [ln.strip() for ln in path.read_text(encoding="utf-8").splitlines() if ln.strip()]
    if len(lines) > words:
        raise SystemExit(
            f"[gen_mem] {path.name} 有 {len(lines)} 个字，超过 --words={words}；"
            "请减少程序/数据，或把 --words 改大（10M08 建议 64，最多约 128）。"
        )
    vals = [int(x, 16) & 0xFFFFFFFF for x in lines]
    vals += [0] * (words - len(vals))
    return vals


def gen_imem(words, vals, msb):
    init = "\n".join(f"        mem[{i}] = 32'h{v:08x};" for i, v in enumerate(vals))
    return f"""`timescale 1ns/1ps
//------------------------------------------------------------------
// imem: {words} x 32 指令存储器（上板版，组合读）
//   由 tools/gen_mem.py 生成，请勿手改；要换程序请重新运行脚本。
//------------------------------------------------------------------
module imem (
    input  wire [31:0] addr,
    output wire [31:0] instr
);
    reg [31:0] mem [0:{words - 1}];

    initial begin
{init}
    end

    assign instr = mem[addr[{msb}:2]];
endmodule
"""


def gen_dmem(words, vals, msb):
    init = "\n".join(f"        mem[{i}] = 32'h{v:08x};" for i, v in enumerate(vals))
    return f"""`timescale 1ns/1ps
//------------------------------------------------------------------
// dmem: {words} x 32 数据存储器（上板版，组合读 + 上升沿写）
//   ce 是单步时钟使能；由 tools/gen_mem.py 生成，请勿手改。
//------------------------------------------------------------------
module dmem (
    input  wire        clk,
    input  wire        ce,
    input  wire        memread,
    input  wire        memwrite,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output wire [31:0] rdata
);
    reg [31:0] mem [0:{words - 1}];

    initial begin
{init}
    end

    assign rdata = mem[addr[{msb}:2]];

    always @(posedge clk) begin
        if (ce && memwrite)
            mem[addr[{msb}:2]] <= wdata;
    end
endmodule
"""


def main():
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass
    ap = argparse.ArgumentParser()
    ap.add_argument("asm", type=Path, help="汇编源文件，例如 test/prog1.asm")
    ap.add_argument("--words", type=int, default=64,
                    help="imem/dmem 深度，必须是 2 的幂（默认 64）")
    ap.add_argument("--rtl-dir", type=Path, default=ROOT / "rtl",
                    help="输出目录（默认 rtl/）")
    args = ap.parse_args()

    words = args.words
    if words < 2 or (words & (words - 1)) != 0:
        raise SystemExit("[gen_mem] --words 必须是 2 的幂，例如 32/64/128")
    msb = words.bit_length()  # 32->6, 64->7, 128->8, 256->9

    asm = args.asm.resolve()
    if not asm.exists():
        raise SystemExit(f"[gen_mem] 找不到 {asm}")
    asm_py = ROOT / "test" / "asm.py"
    subprocess.run([sys.executable, str(asm_py), str(asm)], check=True)

    base = asm.with_suffix("")
    imem_hex = Path(str(base) + ".imem.hex")
    dmem_hex = Path(str(base) + ".dmem.hex")
    if not imem_hex.exists() or not dmem_hex.exists():
        raise SystemExit("[gen_mem] 汇编器没有生成预期的 hex 文件")

    imem_vals = read_hex(imem_hex, words)
    dmem_vals = read_hex(dmem_hex, words)

    rtl = args.rtl_dir
    rtl.mkdir(parents=True, exist_ok=True)
    (rtl / "imem.v").write_text(gen_imem(words, imem_vals, msb), encoding="utf-8")
    (rtl / "dmem.v").write_text(gen_dmem(words, dmem_vals, msb), encoding="utf-8")

    print(f"[gen_mem] 程序: {asm.name}")
    print(f"[gen_mem] 深度: {words} 字（地址位 addr[{msb}:2]）")
    print(f"[gen_mem] 指令数: {len([x for x in imem_hex.read_text().splitlines() if x.strip()])}")
    print(f"[gen_mem] 数据字数: {len([x for x in dmem_hex.read_text().splitlines() if x.strip()])}")
    print(f"[gen_mem] 已生成: {rtl / 'imem.v'} / {rtl / 'dmem.v'}")


if __name__ == "__main__":
    main()
